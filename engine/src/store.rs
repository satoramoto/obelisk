//! PostgreSQL: where the engine reads the watchlist and writes what it hears (Ruby: Tape::Writer and
//! each model's `record!`). Rails' migrations own every table; each statement here names the columns
//! it writes and their SQL types, and CI runs these against the schema Rails builds (docs/engine.md,
//! "The boundary").
//!
//! A market is found by its exchange and symbol in the same statement that writes its rows, so the
//! store keeps no ids. A row for a market not in `markets` is left out, as in Ruby.

use std::collections::HashMap;

use chrono::{DateTime, DurationRound, TimeDelta, Utc};
use serde_json::{Value, json};
use tokio_postgres::{Client, NoTls, Transaction};

use crate::error::Error;
use crate::event::{Exchange, Level, Symbol};
use crate::money::ToFloatColumn;
use crate::tape::{Batch, INTERVAL};

pub struct Store {
    client: Client,
}

impl Store {
    pub async fn connect(url: &str) -> Result<Store, Error> {
        let (client, connection) = tokio_postgres::connect(url, NoTls).await?;
        tokio::spawn(async move {
            if let Err(error) = connection.await {
                crate::log!("database connection: {error}");
            }
        });
        // Rails keeps UTC in its `timestamp` columns; every time sent from here is UTC.
        client.batch_execute("SET TIME ZONE 'UTC'").await?;
        Ok(Store { client })
    }

    pub fn is_closed(&self) -> bool {
        self.client.is_closed()
    }

    /// The symbols `exchange` lists for every watched pair (Ruby: Watch.symbols_by_exchange).
    pub async fn watched_symbols(&self, exchange: Exchange) -> Result<Vec<Symbol>, Error> {
        let rows = self
            .client
            .query(
                "SELECT listings.symbol FROM listings
                 JOIN watches ON watches.base = listings.base AND watches.quote = listings.quote
                 WHERE listings.exchange = $1 ORDER BY listings.symbol",
                &[&exchange.name()],
            )
            .await?;
        Ok(rows.iter().map(|row| row.get(0)).collect())
    }

    /// Adds a `markets` row for each of `symbols` that has none, with the pair its listing names
    /// (Ruby: Market.watch!).
    pub async fn add_markets(&self, exchange: Exchange, symbols: &[Symbol]) -> Result<(), Error> {
        self.client
            .execute(
                "INSERT INTO markets (exchange, symbol, base, quote, asset_class, created_at, updated_at)
                 SELECT exchange, symbol, base, quote, 'crypto', now(), now() FROM listings
                 WHERE exchange = $1 AND symbol = ANY($2::text[])
                 ON CONFLICT (exchange, symbol) DO NOTHING",
                &[&exchange.name(), &symbols],
            )
            .await?;
        Ok(())
    }

    /// Saves one drain in one transaction, one statement a table.
    pub async fn save(&mut self, batch: &Batch) -> Result<(), Error> {
        let transaction = self.client.transaction().await?;
        tickers(&transaction, batch).await?;
        books(&transaction, batch).await?;
        candles(&transaction, batch).await?;
        trades(&transaction, batch).await?;
        quotes(&transaction, batch).await?;
        feed(&transaction, batch).await?;
        transaction.commit().await?;
        Ok(())
    }
}

fn float<T: ToFloatColumn>(money: Option<T>) -> Option<f64> {
    money.map(ToFloatColumn::to_float_column)
}

/// Each market's ticker, replaced in place (Ruby: Ticker.record!).
async fn tickers(transaction: &Transaction<'_>, batch: &Batch) -> Result<(), Error> {
    if batch.ticks.is_empty() {
        return Ok(());
    }
    let ticks = &batch.ticks;
    let symbols: Vec<&str> = ticks.iter().map(|tick| tick.symbol.as_str()).collect();
    let bids: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.bid)).collect();
    let bid_sizes: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.bid_size)).collect();
    let asks: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.ask)).collect();
    let ask_sizes: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.ask_size)).collect();
    let lasts: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.last)).collect();
    let volumes: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.volume_24h)).collect();
    let changes: Vec<Option<f64>> = ticks.iter().map(|tick| float(tick.change_24h)).collect();
    let times: Vec<DateTime<Utc>> = ticks.iter().map(|tick| tick.at).collect();
    transaction
        .execute(
            "INSERT INTO tickers (market_id, bid, bid_size, ask, ask_size, last, volume_24h, change_24h,
                                  observed_at, created_at, updated_at)
             SELECT markets.id, t.bid, t.bid_size, t.ask, t.ask_size, t.last, t.volume_24h, t.change_24h,
                    t.observed_at, $1::timestamptz, $1::timestamptz
             FROM unnest($3::text[], $4::float8[], $5::float8[], $6::float8[], $7::float8[], $8::float8[],
                         $9::float8[], $10::float8[], $11::timestamptz[])
                  AS t(symbol, bid, bid_size, ask, ask_size, last, volume_24h, change_24h, observed_at)
             JOIN markets ON markets.exchange = $2 AND markets.symbol = t.symbol
             ON CONFLICT (market_id) DO UPDATE SET
               bid = excluded.bid, bid_size = excluded.bid_size, ask = excluded.ask, ask_size = excluded.ask_size,
               last = excluded.last, volume_24h = excluded.volume_24h, change_24h = excluded.change_24h,
               observed_at = excluded.observed_at, updated_at = excluded.updated_at",
            &[
                &batch.at,
                &batch.exchange.name(),
                &symbols,
                &bids,
                &bid_sizes,
                &asks,
                &ask_sizes,
                &lasts,
                &volumes,
                &changes,
                &times,
            ],
        )
        .await?;
    Ok(())
}

/// A book side as Rails reads it: [[price, size], ...], best first.
fn levels(side: &[Level]) -> Value {
    Value::Array(side.iter().map(|(price, qty)| json!([price.to_float_column(), qty.to_float_column()])).collect())
}

/// Each market's top levels, replaced in place (Ruby: BookSnapshot.record!).
async fn books(transaction: &Transaction<'_>, batch: &Batch) -> Result<(), Error> {
    if batch.books.is_empty() {
        return Ok(());
    }
    let symbols: Vec<&str> = batch.books.iter().map(|book| book.symbol.as_str()).collect();
    let times: Vec<DateTime<Utc>> = batch.books.iter().map(|book| book.at).collect();
    let bids: Vec<Value> = batch.books.iter().map(|book| levels(&book.bids)).collect();
    let asks: Vec<Value> = batch.books.iter().map(|book| levels(&book.asks)).collect();
    transaction
        .execute(
            "INSERT INTO book_snapshots (market_id, bids, asks, observed_at, created_at, updated_at)
             SELECT markets.id, t.bids, t.asks, t.observed_at, $1::timestamptz, $1::timestamptz
             FROM unnest($3::text[], $4::json[], $5::json[], $6::timestamptz[]) AS t(symbol, bids, asks, observed_at)
             JOIN markets ON markets.exchange = $2 AND markets.symbol = t.symbol
             ON CONFLICT (market_id) DO UPDATE SET
               bids = excluded.bids, asks = excluded.asks, observed_at = excluded.observed_at,
               updated_at = excluded.updated_at",
            &[&batch.at, &batch.exchange.name(), &symbols, &bids, &asks, &times],
        )
        .await?;
    Ok(())
}

/// One-minute bars; a bar written again replaces what was there (Ruby: Candle.record!).
async fn candles(transaction: &Transaction<'_>, batch: &Batch) -> Result<(), Error> {
    if batch.bars.is_empty() {
        return Ok(());
    }
    let bars = &batch.bars;
    let symbols: Vec<&str> = bars.iter().map(|bar| bar.symbol.as_str()).collect();
    let opened: Vec<DateTime<Utc>> = bars.iter().map(|bar| bar.opened_at).collect();
    let opens: Vec<f64> = bars.iter().map(|bar| bar.open.to_float_column()).collect();
    let highs: Vec<f64> = bars.iter().map(|bar| bar.high.to_float_column()).collect();
    let lows: Vec<f64> = bars.iter().map(|bar| bar.low.to_float_column()).collect();
    let closes: Vec<f64> = bars.iter().map(|bar| bar.close.to_float_column()).collect();
    let volumes: Vec<f64> = bars.iter().map(|bar| bar.volume.to_float_column()).collect();
    let trades: Vec<i32> = bars.iter().map(|bar| bar.trades).collect();
    let bid_closes: Vec<Option<f64>> = bars.iter().map(|bar| float(bar.bid_close)).collect();
    let ask_closes: Vec<Option<f64>> = bars.iter().map(|bar| float(bar.ask_close)).collect();
    let interval = INTERVAL as i32;
    transaction
        .execute(
            "INSERT INTO candles (market_id, interval, opened_at, open, high, low, close, volume, trades,
                                  bid_close, ask_close, created_at, updated_at)
             SELECT markets.id, $3::integer, t.opened_at, t.open, t.high, t.low, t.close, t.volume, t.trades,
                    t.bid_close, t.ask_close, $1::timestamptz, $1::timestamptz
             FROM unnest($4::text[], $5::timestamptz[], $6::float8[], $7::float8[], $8::float8[], $9::float8[],
                         $10::float8[], $11::integer[], $12::float8[], $13::float8[])
                  AS t(symbol, opened_at, open, high, low, close, volume, trades, bid_close, ask_close)
             JOIN markets ON markets.exchange = $2 AND markets.symbol = t.symbol
             ON CONFLICT (market_id, interval, opened_at) DO UPDATE SET
               open = excluded.open, high = excluded.high, low = excluded.low, close = excluded.close,
               volume = excluded.volume, trades = excluded.trades, bid_close = excluded.bid_close,
               ask_close = excluded.ask_close, updated_at = excluded.updated_at",
            &[
                &batch.at,
                &batch.exchange.name(),
                &interval,
                &symbols,
                &opened,
                &opens,
                &highs,
                &lows,
                &closes,
                &volumes,
                &trades,
                &bid_closes,
                &ask_closes,
            ],
        )
        .await?;
    Ok(())
}

/// Every trade as the exchange sent it; one sent twice is kept once, as last sent (Ruby: Trade.record!).
async fn trades(transaction: &Transaction<'_>, batch: &Batch) -> Result<(), Error> {
    // PostgreSQL refuses one statement that upserts a row twice.
    let mut latest = HashMap::new();
    for print in &batch.prints {
        latest.insert((print.symbol.as_str(), print.trade_id.as_str(), print.at), print);
    }
    if latest.is_empty() {
        return Ok(());
    }
    let prints: Vec<_> = latest.into_values().collect();
    let symbols: Vec<&str> = prints.iter().map(|print| print.symbol.as_str()).collect();
    let ids: Vec<&str> = prints.iter().map(|print| print.trade_id.as_str()).collect();
    let sides: Vec<&str> = prints.iter().map(|print| print.side.as_str()).collect();
    let prices: Vec<f64> = prints.iter().map(|print| print.price.to_float_column()).collect();
    let sizes: Vec<f64> = prints.iter().map(|print| print.size.to_float_column()).collect();
    let times: Vec<DateTime<Utc>> = prints.iter().map(|print| print.at).collect();
    transaction
        .execute(
            "INSERT INTO trades (market_id, trade_id, side, price, size, traded_at, created_at)
             SELECT markets.id, t.trade_id, t.side, t.price, t.size, t.traded_at, $1::timestamptz
             FROM unnest($3::text[], $4::text[], $5::text[], $6::float8[], $7::float8[], $8::timestamptz[])
                  AS t(symbol, trade_id, side, price, size, traded_at)
             JOIN markets ON markets.exchange = $2 AND markets.symbol = t.symbol
             ON CONFLICT (market_id, trade_id, traded_at) DO UPDATE SET price = excluded.price, size = excluded.size",
            &[&batch.at, &batch.exchange.name(), &symbols, &ids, &sides, &prices, &sizes, &times],
        )
        .await?;
    Ok(())
}

/// Every market's top of book in this second, if it has both a bid and an ask (Ruby: Quote.record!).
async fn quotes(transaction: &Transaction<'_>, batch: &Batch) -> Result<(), Error> {
    let quoted: Vec<_> = batch.quotes.iter().filter(|tick| tick.bid.is_some() && tick.ask.is_some()).collect();
    if quoted.is_empty() {
        return Ok(());
    }
    let second = batch.at.duration_trunc(TimeDelta::seconds(1)).unwrap_or(batch.at);
    let symbols: Vec<&str> = quoted.iter().map(|tick| tick.symbol.as_str()).collect();
    let times: Vec<DateTime<Utc>> = quoted.iter().map(|tick| tick.at).collect();
    let bids: Vec<Option<f64>> = quoted.iter().map(|tick| float(tick.bid)).collect();
    let bid_sizes: Vec<Option<f64>> = quoted.iter().map(|tick| float(tick.bid_size)).collect();
    let asks: Vec<Option<f64>> = quoted.iter().map(|tick| float(tick.ask)).collect();
    let ask_sizes: Vec<Option<f64>> = quoted.iter().map(|tick| float(tick.ask_size)).collect();
    transaction
        .execute(
            "INSERT INTO quotes (market_id, sampled_at, observed_at, bid, bid_size, ask, ask_size)
             SELECT markets.id, $1::timestamptz, t.observed_at, t.bid, t.bid_size, t.ask, t.ask_size
             FROM unnest($3::text[], $4::timestamptz[], $5::float8[], $6::float8[], $7::float8[], $8::float8[])
                  AS t(symbol, observed_at, bid, bid_size, ask, ask_size)
             JOIN markets ON markets.exchange = $2 AND markets.symbol = t.symbol
             ON CONFLICT (market_id, sampled_at) DO UPDATE SET
               observed_at = excluded.observed_at, bid = excluded.bid, bid_size = excluded.bid_size,
               ask = excluded.ask, ask_size = excluded.ask_size",
            &[&second, &batch.exchange.name(), &symbols, &times, &bids, &bid_sizes, &asks, &ask_sizes],
        )
        .await?;
    Ok(())
}

/// What the feed did since the last drain: the state is the latest, the times are the latest the news
/// has, and the counts add up (Ruby: Feed.record!).
async fn feed(transaction: &Transaction<'_>, batch: &Batch) -> Result<(), Error> {
    let Some(news) = &batch.news else { return Ok(()) };
    let state = news.state.unwrap_or(crate::tape::FeedState::Connected).as_str();
    transaction
        .execute(
            "INSERT INTO feeds (exchange, state, connected_at, last_message_at, messages, reconnects, gaps,
                                last_error, failed_at, created_at, updated_at)
             VALUES ($1, $2, $3::timestamptz, $4::timestamptz, $5, $6, $7, $8, $9::timestamptz, $10::timestamptz,
                     $10::timestamptz)
             ON CONFLICT (exchange) DO UPDATE SET
               state = excluded.state,
               connected_at = COALESCE(excluded.connected_at, feeds.connected_at),
               last_message_at = COALESCE(excluded.last_message_at, feeds.last_message_at),
               messages = feeds.messages + excluded.messages,
               reconnects = feeds.reconnects + excluded.reconnects,
               gaps = feeds.gaps + excluded.gaps,
               last_error = COALESCE(excluded.last_error, feeds.last_error),
               failed_at = COALESCE(excluded.failed_at, feeds.failed_at),
               updated_at = excluded.updated_at",
            &[
                &batch.exchange.name(),
                &state,
                &news.connected_at,
                &news.last_message_at,
                &news.messages,
                &news.reconnects,
                &news.gaps,
                &news.last_error,
                &news.failed_at,
                &batch.at,
            ],
        )
        .await?;
    Ok(())
}
