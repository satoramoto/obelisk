//! The store against the schema Rails builds: CI loads it with `bin/rails db:test:prepare` on the
//! TimescaleDB image, then runs this (docs/engine.md, "The boundary"). Saved Coinbase messages go
//! through the real code, from the message to the rows Rails reads (AGENTS.md, "Data pipelines").
//!
//! Needs OBELISK_ENGINE_TEST_DATABASE_URL; without it, it says so and passes.

use chrono::{DateTime, Utc};
use serde_json::{Value, json};
use tokio_postgres::NoTls;

use obelisk_engine::coinbase::Coinbase;
use obelisk_engine::event::Exchange;
use obelisk_engine::store::Store;
use obelisk_engine::tape::Tape;
use obelisk_engine::venue::Venue;

fn saved(name: &str) -> Value {
    let path = format!("{}/../test/fixtures/files/coinbase/{name}.json", env!("CARGO_MANIFEST_DIR"));
    serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

fn at(text: &str) -> DateTime<Utc> {
    DateTime::parse_from_rfc3339(text).unwrap().with_timezone(&Utc)
}

#[tokio::test]
async fn saves_what_coinbase_said_as_rails_reads_it() {
    let Ok(url) = std::env::var("OBELISK_ENGINE_TEST_DATABASE_URL") else {
        eprintln!("OBELISK_ENGINE_TEST_DATABASE_URL is not set: the store test did not run");
        return;
    };
    let (sql, connection) = tokio_postgres::connect(&url, NoTls).await.unwrap();
    tokio::spawn(connection);
    sql.batch_execute(
        "DELETE FROM trades; DELETE FROM quotes; DELETE FROM candles; DELETE FROM tickers;
         DELETE FROM book_snapshots; DELETE FROM feeds; DELETE FROM markets; DELETE FROM watches;
         DELETE FROM listings;
         INSERT INTO listings (exchange, symbol, base, quote, created_at, updated_at) VALUES
           ('coinbase', 'BTC-USD', 'BTC', 'USD', now(), now()),
           ('coinbase', 'SOL-USD', 'SOL', 'USD', now(), now());
         INSERT INTO watches (base, quote, created_at, updated_at) VALUES ('BTC', 'USD', now(), now());",
    )
    .await
    .unwrap();

    let mut store = Store::connect(&url).await.unwrap();
    let watched = store.watched_symbols(Exchange::Coinbase).await.unwrap();
    assert_eq!(watched, vec!["BTC-USD".to_string()], "only the watched pair");
    store.add_markets(Exchange::Coinbase, &watched).await.unwrap();
    let market = sql.query_one("SELECT base, quote FROM markets WHERE symbol = 'BTC-USD'", &[]).await.unwrap();
    assert_eq!((market.get::<_, String>(0), market.get::<_, String>(1)), ("BTC".into(), "USD".into()));

    let mut coinbase = Coinbase::default();
    let mut tape = Tape::new(Exchange::Coinbase, None);
    tape.connected(at("2026-12-01T18:30:37Z"));
    for name in ["ticker", "l2_snapshot", "l2_update", "market_trades"] {
        tape.heard(coinbase.read(&saved(name)).unwrap(), at("2026-12-01T18:30:39Z"));
    }
    let batch = tape.drain(at("2026-12-01T18:30:40.250Z"));
    store.save(&batch).await.unwrap();

    let ticker = sql
        .query_one("SELECT bid, bid_size, ask, last, volume_24h, change_24h, observed_at::text FROM tickers", &[])
        .await
        .unwrap();
    assert_eq!(ticker.get::<_, f64>("bid"), 96512.33);
    assert_eq!(ticker.get::<_, f64>("bid_size"), 0.4125);
    assert_eq!(ticker.get::<_, f64>("ask"), 96512.34);
    assert_eq!(ticker.get::<_, f64>("last"), 96512.34);
    assert_eq!(ticker.get::<_, f64>("volume_24h"), 8012.45218734);
    assert_eq!(ticker.get::<_, f64>("change_24h"), 1.2345);
    assert!(ticker.get::<_, String>("observed_at").starts_with("2026-12-01 18:30:37.167"), "kept in UTC");

    let book = sql.query_one("SELECT bids::text, asks::text FROM book_snapshots", &[]).await.unwrap();
    let bids: Value = serde_json::from_str(&book.get::<_, String>(0)).unwrap();
    let asks: Value = serde_json::from_str(&book.get::<_, String>(1)).unwrap();
    assert_eq!(bids, json!([[96512.33, 0.4125]]), "the update took 96510.00 away");
    assert_eq!(asks, json!([[96512.34, 0.02], [96513.0, 0.5], [96515.1, 0.75]]));

    let trades = sql.query("SELECT trade_id, side, price, size FROM trades ORDER BY trade_id", &[]).await.unwrap();
    let trades: Vec<(String, String, f64, f64)> =
        trades.iter().map(|row| (row.get(0), row.get(1), row.get(2), row.get(3))).collect();
    assert_eq!(
        trades,
        vec![("712345678".into(), "buy".into(), 96512.34, 0.015), ("712345679".into(), "sell".into(), 96520.0, 0.1),]
    );

    let candle = sql
        .query_one(
            "SELECT interval, opened_at::text, open, high, low, close, volume, trades, bid_close FROM candles",
            &[],
        )
        .await
        .unwrap();
    assert_eq!(candle.get::<_, i32>("interval"), 60);
    assert!(candle.get::<_, String>("opened_at").starts_with("2026-12-01 18:30:00"));
    assert_eq!((candle.get::<_, f64>("open"), candle.get::<_, f64>("close")), (96512.34, 96520.0));
    assert_eq!((candle.get::<_, f64>("high"), candle.get::<_, f64>("low")), (96520.0, 96512.34));
    assert_eq!(candle.get::<_, f64>("volume"), 0.115);
    assert_eq!(candle.get::<_, i32>("trades"), 2);
    assert_eq!(candle.get::<_, f64>("bid_close"), 96512.33);

    let quote = sql.query_one("SELECT sampled_at::text, bid, ask FROM quotes", &[]).await.unwrap();
    assert!(quote.get::<_, String>(0).starts_with("2026-12-01 18:30:40"), "sampled on the second");
    assert_eq!((quote.get::<_, f64>(1), quote.get::<_, f64>(2)), (96512.33, 96512.34));

    let feed =
        sql.query_one("SELECT state, messages, reconnects FROM feeds WHERE exchange = 'coinbase'", &[]).await.unwrap();
    assert_eq!((feed.get::<_, String>(0), feed.get::<_, i32>(1), feed.get::<_, i32>(2)), ("connected".into(), 4, 0));

    // The same trades again are kept once; the feed's counts add up.
    tape.heard(
        coinbase.read(&json!({ "channel": "market_trades", "events": saved("market_trades")["events"] })).unwrap(),
        Utc::now(),
    );
    store.save(&tape.drain(at("2026-12-01T18:30:41.250Z"))).await.unwrap();
    let count: i64 = sql.query_one("SELECT count(*) FROM trades", &[]).await.unwrap().get(0);
    assert_eq!(count, 2);
    let messages: i32 = sql.query_one("SELECT messages FROM feeds", &[]).await.unwrap().get(0);
    assert_eq!(messages, 5);
}
