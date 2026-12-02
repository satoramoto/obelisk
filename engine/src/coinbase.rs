//! Coinbase Advanced Trade's public WebSocket (docs/feeds.md, "Coinbase"; Ruby: Exchange::Coinbase).
//! Market data channels need no key. One `sequence_num` counts every message on the connection,
//! across channels; a skipped one means the book may be wrong, so it is a gap.

use serde_json::{Value, json};

use crate::error::Error;
use crate::event::{BookChange, Event, Exchange, Level, Print, Symbol, Tick};
use crate::money::{Percent, Price, Qty, Side};
use crate::venue::{Venue, optional, required, time};

const URL: &str = "wss://advanced-trade-ws.coinbase.com";
const CHANNELS: [&str; 3] = ["ticker", "level2", "market_trades"];

#[derive(Default)]
pub struct Coinbase {
    sequence: Option<u64>,
}

impl Venue for Coinbase {
    fn exchange(&self) -> Exchange {
        Exchange::Coinbase
    }

    fn url(&self) -> &'static str {
        URL
    }

    /// The heartbeats channel keeps a quiet connection open; it carries no market data.
    fn subscriptions(&self, symbols: &[Symbol]) -> Vec<Value> {
        let mut messages = self.subscribe(symbols);
        messages.push(json!({ "type": "subscribe", "channel": "heartbeats" }));
        messages
    }

    fn subscribe(&self, symbols: &[Symbol]) -> Vec<Value> {
        channels("subscribe", symbols)
    }

    fn unsubscribe(&self, symbols: &[Symbol]) -> Vec<Value> {
        channels("unsubscribe", symbols)
    }

    fn reset(&mut self) {
        self.sequence = None;
    }

    fn read(&mut self, message: &Value) -> Result<Vec<Event>, Error> {
        if let Some(sequence) = message["sequence_num"].as_u64() {
            self.follow(sequence)?;
        }
        let events = message["events"].as_array().map(Vec::as_slice).unwrap_or_default();
        let mut read = Vec::new();
        for event in events {
            match message["channel"].as_str() {
                Some("ticker") => read.extend(ticks(event, &message["timestamp"])?),
                Some("l2_data") => read.push(book(event, &message["timestamp"])?),
                Some("market_trades") => read.extend(prints(event)?),
                _ => {}
            }
        }
        Ok(read)
    }
}

impl Coinbase {
    fn follow(&mut self, sequence: u64) -> Result<(), Error> {
        if let Some(last) = self.sequence {
            if sequence != last + 1 {
                return Err(Error::Gap { expected: last + 1, got: sequence });
            }
        }
        self.sequence = Some(sequence);
        Ok(())
    }
}

fn channels(kind: &str, symbols: &[Symbol]) -> Vec<Value> {
    if symbols.is_empty() {
        return Vec::new();
    }
    CHANNELS.iter().map(|channel| json!({ "type": kind, "product_ids": symbols, "channel": channel })).collect()
}

/// A ticker event's tickers: `best_bid`, `best_bid_quantity`, `best_ask`, `best_ask_quantity`, `price`,
/// `volume_24_h`, `price_percent_chg_24_h`, at the message's `timestamp`.
fn ticks(event: &Value, timestamp: &Value) -> Result<Vec<Event>, Error> {
    let at = time(timestamp)?;
    let tickers = event["tickers"].as_array().map(Vec::as_slice).unwrap_or_default();
    tickers
        .iter()
        .map(|ticker| {
            Ok(Event::Tick(Tick {
                symbol: required(ticker.get("product_id"), "product_id", |text| Ok(text.to_string()))?,
                at,
                bid: optional(ticker.get("best_bid"), Price::parse)?,
                bid_size: optional(ticker.get("best_bid_quantity"), Qty::parse)?,
                ask: optional(ticker.get("best_ask"), Price::parse)?,
                ask_size: optional(ticker.get("best_ask_quantity"), Qty::parse)?,
                last: optional(ticker.get("price"), Price::parse)?,
                volume_24h: optional(ticker.get("volume_24_h"), Qty::parse)?,
                change_24h: optional(ticker.get("price_percent_chg_24_h"), Percent::parse)?,
            }))
        })
        .collect()
}

/// An l2_data event: `type` snapshot or update, and `updates[]` of `side` (bid or offer),
/// `price_level` and `new_quantity`.
fn book(event: &Value, timestamp: &Value) -> Result<Event, Error> {
    let mut bids = Vec::new();
    let mut asks = Vec::new();
    for update in event["updates"].as_array().map(Vec::as_slice).unwrap_or_default() {
        let level: Level = (
            required(update.get("price_level"), "price_level", Price::parse)?,
            required(update.get("new_quantity"), "new_quantity", Qty::parse)?,
        );
        match update["side"].as_str() {
            Some("bid") => bids.push(level),
            Some("offer") => asks.push(level),
            other => return Err(Error::Parse(format!("book side {other:?}"))),
        }
    }
    Ok(Event::Book(BookChange {
        symbol: required(event.get("product_id"), "product_id", |text| Ok(text.to_string()))?,
        at: time(timestamp)?,
        snapshot: event["type"] == "snapshot",
        bids,
        asks,
    }))
}

/// A market_trades event's trades: `trade_id`, `product_id`, `price`, `size`, `side`, `time`.
fn prints(event: &Value) -> Result<Vec<Event>, Error> {
    let trades = event["trades"].as_array().map(Vec::as_slice).unwrap_or_default();
    trades
        .iter()
        .map(|trade| {
            Ok(Event::Print(Print {
                symbol: required(trade.get("product_id"), "product_id", |text| Ok(text.to_string()))?,
                at: time(&trade["time"])?,
                price: required(trade.get("price"), "price", Price::parse)?,
                size: required(trade.get("size"), "size", Qty::parse)?,
                side: required(trade.get("side"), "side", side)?,
                trade_id: required(trade.get("trade_id"), "trade_id", |text| Ok(text.to_string()))?,
            }))
        })
        .collect()
}

fn side(text: &str) -> Result<Side, Error> {
    match text.to_ascii_lowercase().as_str() {
        "buy" => Ok(Side::Buy),
        "sell" => Ok(Side::Sell),
        _ => Err(Error::Parse(format!("trade side {text:?}"))),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::money::ToFloatColumn;

    /// The saved messages the Ruby feeds' tests read (test/fixtures/files/coinbase), so both are held
    /// to one source.
    fn saved(name: &str) -> Value {
        let path = format!("{}/../test/fixtures/files/coinbase/{name}.json", env!("CARGO_MANIFEST_DIR"));
        serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
    }

    fn price(text: &str) -> Price {
        Price::parse(text).unwrap()
    }

    fn qty(text: &str) -> Qty {
        Qty::parse(text).unwrap()
    }

    #[test]
    fn reads_a_ticker() {
        let events = Coinbase::default().read(&saved("ticker")).unwrap();
        let [Event::Tick(tick)] = events.as_slice() else { panic!("{events:?}") };
        assert_eq!(tick.symbol, "BTC-USD");
        assert_eq!(tick.bid, Some(price("96512.33")));
        assert_eq!(tick.bid_size, Some(qty("0.41250000")));
        assert_eq!(tick.ask, Some(price("96512.34")));
        assert_eq!(tick.ask_size, Some(qty("0.02000000")));
        assert_eq!(tick.last, Some(price("96512.34")));
        assert_eq!(tick.volume_24h, Some(qty("8012.45218734")));
        assert_eq!(tick.change_24h.map(ToFloatColumn::to_float_column), Some(1.2345));
        assert_eq!(tick.at.to_rfc3339(), "2026-12-01T18:30:37.167359596+00:00");
    }

    #[test]
    fn reads_a_book_snapshot_and_update() {
        let mut coinbase = Coinbase::default();
        let snapshot = coinbase.read(&saved("l2_snapshot")).unwrap();
        let [Event::Book(book)] = snapshot.as_slice() else { panic!("{snapshot:?}") };
        assert!(book.snapshot);
        assert_eq!(book.bids, vec![(price("96512.33"), qty("0.4125")), (price("96510.00"), qty("1.5"))]);
        assert_eq!(book.asks, vec![(price("96512.34"), qty("0.02")), (price("96515.10"), qty("0.75"))]);

        let update = coinbase.read(&saved("l2_update")).unwrap();
        let [Event::Book(book)] = update.as_slice() else { panic!("{update:?}") };
        assert!(!book.snapshot);
        assert_eq!(book.bids, vec![(price("96510.00"), qty("0"))]);
    }

    #[test]
    fn reads_trades() {
        let events = Coinbase::default().read(&saved("market_trades")).unwrap();
        let [Event::Print(first), Event::Print(second)] = events.as_slice() else { panic!("{events:?}") };
        assert_eq!(first.trade_id, "712345678");
        assert_eq!(first.price, price("96512.34"));
        assert_eq!(first.size, qty("0.015"));
        assert_eq!(first.side, Side::Buy);
        assert_eq!(first.at.to_rfc3339(), "2026-12-01T18:30:38.912+00:00");
        assert_eq!(second.side, Side::Sell);
    }

    #[test]
    fn a_heartbeat_carries_nothing() {
        assert!(Coinbase::default().read(&saved("heartbeats")).unwrap().is_empty());
    }

    #[test]
    fn a_skipped_sequence_is_a_gap() {
        let mut coinbase = Coinbase::default();
        coinbase.read(&saved("l2_snapshot")).unwrap(); // sequence 1
        let error = coinbase.read(&saved("market_trades")).unwrap_err(); // sequence 3
        assert!(matches!(error, Error::Gap { expected: 2, got: 3 }), "{error}");

        coinbase.reset();
        assert!(coinbase.read(&saved("market_trades")).is_ok());
    }

    #[test]
    fn subscribes_to_each_channel_and_heartbeats() {
        let messages = Coinbase::default().subscriptions(&["BTC-USD".to_string()]);
        assert_eq!(messages.len(), 4);
        assert_eq!(messages[0], json!({ "type": "subscribe", "product_ids": ["BTC-USD"], "channel": "ticker" }));
        assert_eq!(messages[3], json!({ "type": "subscribe", "channel": "heartbeats" }));
        assert!(Coinbase::default().unsubscribe(&[]).is_empty());
    }
}
