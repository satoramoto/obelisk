//! Everything one exchange's feed has heard, in memory (Ruby: Tape and Bar): the latest tick and book
//! of each market, the one-minute bars being built from its trades, and what the feed counted. Once a
//! second `drain` hands what changed to the store as a Batch.

use std::collections::{BTreeMap, BTreeSet, HashMap};

use chrono::{DateTime, Duration, DurationRound, Utc};

use crate::book::OrderBook;
use crate::event::{Event, Exchange, Level, Print, Symbol, Tick};
use crate::money::{Price, Qty};

/// Seconds in a bar.
pub const INTERVAL: i64 = 60;
/// A bar stays open this long after its minute ends, for trades sent late. A trade for a bar already
/// sealed is counted in `late` and left out.
pub const GRACE: i64 = 2;
/// Levels a side saved for each book.
pub const BOOK_LEVELS: usize = 25;

/// A one-minute candle being built from one market's trades.
#[derive(Clone, Debug, PartialEq)]
pub struct Bar {
    pub symbol: Symbol,
    pub opened_at: DateTime<Utc>,
    pub open: Price,
    pub high: Price,
    pub low: Price,
    pub close: Price,
    pub volume: Qty,
    pub trades: i32,
    /// Ours: the ticker's top of book when the bar was last written.
    pub bid_close: Option<Price>,
    pub ask_close: Option<Price>,
}

impl Bar {
    fn first(print: &Print, opened_at: DateTime<Utc>) -> Bar {
        Bar {
            symbol: print.symbol.clone(),
            opened_at,
            open: print.price,
            high: print.price,
            low: print.price,
            close: print.price,
            volume: print.size,
            trades: 1,
            bid_close: None,
            ask_close: None,
        }
    }

    fn add(&mut self, print: &Print) {
        self.high = self.high.max(print.price);
        self.low = self.low.min(print.price);
        self.close = print.price;
        self.volume = self.volume + print.size;
        self.trades += 1;
    }

    pub fn closes_at(&self) -> DateTime<Utc> {
        self.opened_at + Duration::seconds(INTERVAL)
    }
}

/// Where a feed's connection stands, as the `feeds` table's `state` says it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FeedState {
    Connected,
    Reconnecting,
}

impl FeedState {
    pub fn as_str(self) -> &'static str {
        match self {
            FeedState::Connected => "connected",
            FeedState::Reconnecting => "reconnecting",
        }
    }
}

/// What the feed did since the last drain: the state and times are the latest, the counts are what
/// happened in between (Ruby: Tape::FeedNews).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct FeedNews {
    pub state: Option<FeedState>,
    pub connected_at: Option<DateTime<Utc>>,
    pub last_message_at: Option<DateTime<Utc>>,
    pub messages: i32,
    pub reconnects: i32,
    pub gaps: i32,
    pub last_error: Option<String>,
    pub failed_at: Option<DateTime<Utc>>,
}

/// The best levels of one market's book, as saved: BOOK_LEVELS a side, best first.
#[derive(Debug)]
pub struct BookTop {
    pub symbol: Symbol,
    pub at: DateTime<Utc>,
    pub bids: Vec<Level>,
    pub asks: Vec<Level>,
}

/// What changed since the last drain, for the store to save in one transaction.
#[derive(Debug)]
pub struct Batch {
    pub exchange: Exchange,
    pub at: DateTime<Utc>,
    pub ticks: Vec<Tick>,
    pub books: Vec<BookTop>,
    pub bars: Vec<Bar>,
    pub prints: Vec<Print>,
    /// The latest tick of every market while the feed is up, changed or not: one row a second each.
    pub quotes: Vec<Tick>,
    pub news: Option<FeedNews>,
}

impl Batch {
    /// Quotes alone are not news: nothing changed.
    pub fn is_empty(&self) -> bool {
        self.ticks.is_empty()
            && self.books.is_empty()
            && self.bars.is_empty()
            && self.prints.is_empty()
            && self.news.is_none()
    }
}

pub struct Tape {
    exchange: Exchange,
    depth: Option<usize>,
    ticks: HashMap<Symbol, Tick>,
    books: HashMap<Symbol, OrderBook>,
    bars: BTreeMap<(Symbol, DateTime<Utc>), Bar>,
    sealed: Option<DateTime<Utc>>,
    up: bool,
    pub late: u64,
    dirty_ticks: BTreeSet<Symbol>,
    dirty_books: BTreeSet<Symbol>,
    dirty_bars: BTreeSet<(Symbol, DateTime<Utc>)>,
    prints: Vec<Print>,
    news: Option<FeedNews>,
}

impl Tape {
    pub fn new(exchange: Exchange, depth: Option<usize>) -> Tape {
        Tape {
            exchange,
            depth,
            ticks: HashMap::new(),
            books: HashMap::new(),
            bars: BTreeMap::new(),
            sealed: None,
            up: false,
            late: 0,
            dirty_ticks: BTreeSet::new(),
            dirty_books: BTreeSet::new(),
            dirty_bars: BTreeSet::new(),
            prints: Vec::new(),
            news: None,
        }
    }

    pub fn connected(&mut self, at: DateTime<Utc>) {
        let news = self.news.get_or_insert_with(FeedNews::default);
        news.state = Some(FeedState::Connected);
        news.connected_at = Some(at);
        self.up = true;
    }

    pub fn failed(&mut self, error: &crate::error::Error, at: DateTime<Utc>) {
        let news = self.news.get_or_insert_with(FeedNews::default);
        news.state = Some(FeedState::Reconnecting);
        news.reconnects += 1;
        if matches!(error, crate::error::Error::Gap { .. }) {
            news.gaps += 1;
        }
        news.last_error = Some(error.to_string().chars().take(250).collect());
        news.failed_at = Some(at);
        self.up = false;
    }

    /// One message, read into events.
    pub fn heard(&mut self, events: Vec<Event>, at: DateTime<Utc>) {
        let news = self.news.get_or_insert_with(FeedNews::default);
        news.messages += 1;
        news.last_message_at = Some(at);
        for event in events {
            match event {
                Event::Tick(tick) => self.on_tick(tick),
                Event::Book(change) => {
                    let depth = self.depth;
                    self.books
                        .entry(change.symbol.clone())
                        .or_insert_with(|| OrderBook::with_depth(depth))
                        .apply(&change);
                    self.dirty_books.insert(change.symbol);
                }
                Event::Print(print) => self.on_print(print),
            }
        }
    }

    /// Forgets markets no longer watched, so one watched again starts from the exchange's snapshot.
    pub fn forget(&mut self, symbols: &[Symbol]) {
        for symbol in symbols {
            self.ticks.remove(symbol);
            self.books.remove(symbol);
        }
    }

    /// What changed since the last drain. Bars whose minute and grace have passed by `now` are handed
    /// on for the last time and forgotten.
    pub fn drain(&mut self, now: DateTime<Utc>) -> Batch {
        let mut bars = Vec::new();
        for key in std::mem::take(&mut self.dirty_bars) {
            if let Some(bar) = self.bars.get_mut(&key) {
                if let Some(tick) = self.ticks.get(&key.0) {
                    bar.bid_close = tick.bid;
                    bar.ask_close = tick.ask;
                }
                bars.push(bar.clone());
            }
        }
        let sealed = now - Duration::seconds(GRACE);
        self.sealed = Some(sealed);
        self.bars.retain(|_, bar| bar.closes_at() > sealed);

        let ticks = std::mem::take(&mut self.dirty_ticks)
            .into_iter()
            .filter_map(|symbol| self.ticks.get(&symbol).cloned())
            .collect();
        let books = std::mem::take(&mut self.dirty_books)
            .into_iter()
            .filter_map(|symbol| {
                let book = self.books.get(&symbol)?;
                Some(BookTop {
                    at: book.at.unwrap_or(now),
                    bids: book.bids(BOOK_LEVELS),
                    asks: book.asks(BOOK_LEVELS),
                    symbol,
                })
            })
            .collect();
        let quotes = if self.up { self.ticks.values().cloned().collect() } else { Vec::new() };

        Batch {
            exchange: self.exchange,
            at: now,
            ticks,
            books,
            bars,
            prints: std::mem::take(&mut self.prints),
            quotes,
            news: self.news.take(),
        }
    }

    fn on_tick(&mut self, tick: Tick) {
        let symbol = tick.symbol.clone();
        let merged = match self.ticks.get(&symbol) {
            Some(before) => tick.over(before),
            None => tick,
        };
        self.ticks.insert(symbol.clone(), merged);
        self.dirty_ticks.insert(symbol);
    }

    /// Every trade is handed on as heard, late ones too; only a bar still open counts it.
    fn on_print(&mut self, print: Print) {
        let opened_at = print.at.duration_trunc(Duration::seconds(INTERVAL)).unwrap_or(print.at);
        if self.sealed.is_some_and(|sealed| opened_at + Duration::seconds(INTERVAL) <= sealed) {
            self.late += 1;
        } else {
            let key = (print.symbol.clone(), opened_at);
            match self.bars.get_mut(&key) {
                Some(bar) => bar.add(&print),
                None => {
                    self.bars.insert(key.clone(), Bar::first(&print, opened_at));
                }
            }
            self.dirty_bars.insert(key);
        }
        self.prints.push(print);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::money::Side;

    fn at(text: &str) -> DateTime<Utc> {
        DateTime::parse_from_rfc3339(text).unwrap().with_timezone(&Utc)
    }

    fn print(price: &str, size: &str, time: &str) -> Event {
        Event::Print(Print {
            symbol: "BTC-USD".into(),
            at: at(time),
            price: Price::parse(price).unwrap(),
            size: Qty::parse(size).unwrap(),
            side: Side::Buy,
            trade_id: time.into(),
        })
    }

    fn tick(bid: Option<&str>, last: Option<&str>) -> Event {
        Event::Tick(Tick {
            symbol: "BTC-USD".into(),
            at: at("2026-12-01T18:30:00Z"),
            bid: bid.map(|text| Price::parse(text).unwrap()),
            bid_size: None,
            ask: None,
            ask_size: None,
            last: last.map(|text| Price::parse(text).unwrap()),
            volume_24h: None,
            change_24h: None,
        })
    }

    #[test]
    fn builds_a_minute_bar_from_trades() {
        let mut tape = Tape::new(Exchange::Coinbase, None);
        tape.heard(
            vec![print("10", "1", "2026-12-01T18:30:01Z"), print("12", "2", "2026-12-01T18:30:20Z")],
            Utc::now(),
        );
        tape.heard(vec![print("9", "0.5", "2026-12-01T18:30:59Z")], Utc::now());
        let batch = tape.drain(at("2026-12-01T18:31:00Z"));
        let [bar] = batch.bars.as_slice() else { panic!("{:?}", batch.bars) };
        assert_eq!(bar.opened_at, at("2026-12-01T18:30:00Z"));
        assert_eq!(
            (bar.open, bar.high, bar.low, bar.close),
            (
                Price::parse("10").unwrap(),
                Price::parse("12").unwrap(),
                Price::parse("9").unwrap(),
                Price::parse("9").unwrap()
            )
        );
        assert_eq!(bar.volume, Qty::parse("3.5").unwrap());
        assert_eq!(bar.trades, 3);
        assert_eq!(batch.prints.len(), 3);
    }

    #[test]
    fn a_trade_for_a_sealed_bar_is_late() {
        let mut tape = Tape::new(Exchange::Coinbase, None);
        tape.drain(at("2026-12-01T18:31:03Z"));
        tape.heard(vec![print("10", "1", "2026-12-01T18:30:59Z")], Utc::now());
        let batch = tape.drain(at("2026-12-01T18:31:04Z"));
        assert!(batch.bars.is_empty());
        assert_eq!(batch.prints.len(), 1, "a late trade is still saved");
        assert_eq!(tape.late, 1);
    }

    #[test]
    fn a_tick_keeps_what_the_next_one_leaves_out() {
        let mut tape = Tape::new(Exchange::Coinbase, None);
        tape.connected(Utc::now());
        tape.heard(vec![tick(Some("10"), Some("11"))], Utc::now());
        tape.heard(vec![tick(None, Some("12"))], Utc::now());
        let batch = tape.drain(Utc::now());
        assert_eq!(batch.ticks[0].bid, Some(Price::parse("10").unwrap()));
        assert_eq!(batch.ticks[0].last, Some(Price::parse("12").unwrap()));
        assert_eq!(batch.quotes.len(), 1);
    }

    #[test]
    fn quotes_stop_while_the_feed_is_down() {
        let mut tape = Tape::new(Exchange::Coinbase, None);
        tape.connected(Utc::now());
        tape.heard(vec![tick(Some("10"), None)], Utc::now());
        tape.failed(&crate::error::Error::Gap { expected: 2, got: 3 }, Utc::now());
        let batch = tape.drain(Utc::now());
        assert!(batch.quotes.is_empty());
        let news = batch.news.unwrap();
        assert_eq!((news.state, news.reconnects, news.gaps), (Some(FeedState::Reconnecting), 1, 1));
        assert!(tape.drain(Utc::now()).is_empty());
    }
}
