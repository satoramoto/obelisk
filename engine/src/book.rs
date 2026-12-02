//! One market's order book, kept in memory and changed by BookChanges (Ruby: OrderBook). Each side is
//! ordered by price, so the best levels are read off one end without sorting.

use std::collections::BTreeMap;

use chrono::{DateTime, Utc};

use crate::event::{BookChange, Level};
use crate::money::{Price, Qty};

#[derive(Debug, Default)]
pub struct OrderBook {
    bids: BTreeMap<Price, Qty>,
    asks: BTreeMap<Price, Qty>,
    /// Keep only this many levels a side, for exchanges that do not say when a level falls below the
    /// depth subscribed to (Kraken).
    depth: Option<usize>,
    pub at: Option<DateTime<Utc>>,
}

impl OrderBook {
    pub fn with_depth(depth: Option<usize>) -> OrderBook {
        OrderBook { depth, ..OrderBook::default() }
    }

    pub fn apply(&mut self, change: &BookChange) {
        if change.snapshot {
            self.bids.clear();
            self.asks.clear();
        }
        set(&mut self.bids, &change.bids);
        set(&mut self.asks, &change.asks);
        if let Some(depth) = self.depth {
            while self.bids.len() > depth {
                self.bids.pop_first();
            }
            while self.asks.len() > depth {
                self.asks.pop_last();
            }
        }
        self.at = Some(change.at);
    }

    /// The best `count` bids, highest first.
    pub fn bids(&self, count: usize) -> Vec<Level> {
        self.bids.iter().rev().take(count).map(|(price, qty)| (*price, *qty)).collect()
    }

    /// The best `count` asks, lowest first.
    pub fn asks(&self, count: usize) -> Vec<Level> {
        self.asks.iter().take(count).map(|(price, qty)| (*price, *qty)).collect()
    }
}

fn set(side: &mut BTreeMap<Price, Qty>, levels: &[Level]) {
    for (price, qty) in levels {
        if qty.is_zero() {
            side.remove(price);
        } else {
            side.insert(*price, *qty);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn level(price: &str, qty: &str) -> Level {
        (Price::parse(price).unwrap(), Qty::parse(qty).unwrap())
    }

    fn change(snapshot: bool, bids: Vec<Level>, asks: Vec<Level>) -> BookChange {
        BookChange { symbol: "BTC-USD".into(), at: Utc::now(), snapshot, bids, asks }
    }

    #[test]
    fn a_snapshot_replaces_and_an_update_sets_or_removes() {
        let mut book = OrderBook::default();
        book.apply(&change(true, vec![level("10", "1"), level("9", "2")], vec![level("11", "3")]));
        book.apply(&change(false, vec![level("10", "0"), level("8", "4")], vec![]));
        assert_eq!(book.bids(5), vec![level("9", "2"), level("8", "4")]);
        assert_eq!(book.asks(5), vec![level("11", "3")]);

        book.apply(&change(true, vec![level("7", "1")], vec![]));
        assert_eq!(book.bids(5), vec![level("7", "1")]);
        assert!(book.asks(5).is_empty());
    }

    #[test]
    fn a_depth_keeps_only_the_best_levels() {
        let mut book = OrderBook::with_depth(Some(1));
        book.apply(&change(false, vec![level("9", "1"), level("10", "1")], vec![level("12", "1"), level("11", "1")]));
        assert_eq!(book.bids(5), vec![level("10", "1")]);
        assert_eq!(book.asks(5), vec![level("11", "1")]);
    }
}
