//! What an exchange's messages are read into, in one shape whichever exchange sent them: the Ruby
//! feeds' Tick, BookChange and Print (docs/feeds.md, "One shape for three exchanges").

use chrono::{DateTime, Utc};

use crate::error::Error;
use crate::money::{Percent, Price, Qty, Side};

/// The exchanges Obelisk reads. Each name is the one the `markets` and `feeds` tables use.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Exchange {
    Coinbase,
    Kraken,
    CryptoCom,
}

impl Exchange {
    pub fn parse(name: &str) -> Result<Exchange, Error> {
        match name.trim() {
            "coinbase" => Ok(Exchange::Coinbase),
            "kraken" => Ok(Exchange::Kraken),
            "cryptocom" => Ok(Exchange::CryptoCom),
            other => Err(Error::Config(format!("no exchange named {other:?}"))),
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Exchange::Coinbase => "coinbase",
            Exchange::Kraken => "kraken",
            Exchange::CryptoCom => "cryptocom",
        }
    }
}

/// A market in its exchange's own symbol ("BTC-USD" on Coinbase).
pub type Symbol = String;

/// A market's top of book and last price at `at`. A figure the exchange did not send is None.
#[derive(Clone, Debug, PartialEq)]
pub struct Tick {
    pub symbol: Symbol,
    pub at: DateTime<Utc>,
    pub bid: Option<Price>,
    pub bid_size: Option<Qty>,
    pub ask: Option<Price>,
    pub ask_size: Option<Qty>,
    pub last: Option<Price>,
    pub volume_24h: Option<Qty>,
    pub change_24h: Option<Percent>,
}

impl Tick {
    /// This tick over the one before: a figure this one lacks keeps the last one (Kraken sends only
    /// what changed).
    pub fn over(self, before: &Tick) -> Tick {
        Tick {
            bid: self.bid.or(before.bid),
            bid_size: self.bid_size.or(before.bid_size),
            ask: self.ask.or(before.ask),
            ask_size: self.ask_size.or(before.ask_size),
            last: self.last.or(before.last),
            volume_24h: self.volume_24h.or(before.volume_24h),
            change_24h: self.change_24h.or(before.change_24h),
            ..self
        }
    }
}

/// One level of a book: a price and the quantity resting there. Zero takes the level away.
pub type Level = (Price, Qty);

/// A change to a market's book: a snapshot replaces it, an update sets each level it names.
#[derive(Clone, Debug, PartialEq)]
pub struct BookChange {
    pub symbol: Symbol,
    pub at: DateTime<Utc>,
    pub snapshot: bool,
    pub bids: Vec<Level>,
    pub asks: Vec<Level>,
}

/// One trade, as the exchange sent it.
#[derive(Clone, Debug, PartialEq)]
pub struct Print {
    pub symbol: Symbol,
    pub at: DateTime<Utc>,
    pub price: Price,
    pub size: Qty,
    pub side: Side,
    pub trade_id: String,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Event {
    Tick(Tick),
    Book(BookChange),
    Print(Print),
}
