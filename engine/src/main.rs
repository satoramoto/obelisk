//! `obelisk-engine`: hears the exchanges this node is given and writes what they say to PostgreSQL,
//! following the watchlist Rails keeps there (docs/engine.md). SIGTERM or ^C writes what is in hand
//! and ends it.

use std::process::ExitCode;
use std::time::Duration;

use tokio::signal::unix::{SignalKind, signal};
use tokio::sync::{mpsc, watch};

use obelisk_engine::error::Error;
use obelisk_engine::event::Exchange;
use obelisk_engine::log;
use obelisk_engine::store::Store;
use obelisk_engine::stream::{Stream, follow};
use obelisk_engine::tape::Batch;
use obelisk_engine::venue;

const DATABASE_URL: &str = "postgres://obelisk:obelisk@localhost:5432/obelisk_development";

struct Config {
    database_url: String,
    exchanges: Vec<Exchange>,
    node: String,
}

impl Config {
    fn from_env() -> Result<Config, Error> {
        let exchanges = std::env::var("OBELISK_EXCHANGES").unwrap_or_else(|_| "coinbase".into());
        Ok(Config {
            database_url: std::env::var("DATABASE_URL").unwrap_or_else(|_| DATABASE_URL.into()),
            exchanges: exchanges.split(',').map(Exchange::parse).collect::<Result<_, _>>()?,
            node: std::env::var("OBELISK_NODE")
                .or_else(|_| std::env::var("HOSTNAME"))
                .unwrap_or_else(|_| "local".into()),
        })
    }
}

#[tokio::main]
async fn main() -> ExitCode {
    match run().await {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            log!("engine: {error}");
            ExitCode::FAILURE
        }
    }
}

async fn run() -> Result<(), Error> {
    let config = Config::from_env()?;
    let names: Vec<&str> = config.exchanges.iter().map(|exchange| exchange.name()).collect();
    log!("engine on {}: {}", config.node, names.join(", "));

    let writer_store = Store::connect(&config.database_url).await?;
    let (batches, queued) = mpsc::unbounded_channel();
    let (stop, stopping) = watch::channel(false);
    let mut streams = Vec::new();
    for exchange in config.exchanges {
        let venue = venue::named(exchange)?;
        let (watchlist, watching) = watch::channel(Vec::new());
        tokio::spawn(follow(Store::connect(&config.database_url).await?, exchange, watchlist));
        streams.push(tokio::spawn(Stream::new(venue, watching, batches.clone(), stopping.clone()).run()));
    }
    drop(batches);
    let writer = tokio::spawn(write(writer_store, config.database_url, queued));

    stopped().await?;
    log!("engine: stopping");
    let _ = stop.send(true);
    for stream in streams {
        let _ = stream.await;
    }
    let _ = writer.await;
    log!("engine: stopped");
    Ok(())
}

async fn stopped() -> Result<(), Error> {
    let mut term = signal(SignalKind::terminate()).map_err(|error| Error::Config(error.to_string()))?;
    tokio::select! {
        _ = tokio::signal::ctrl_c() => {}
        _ = term.recv() => {}
    }
    Ok(())
}

/// Saves each drain as it comes, in its own task so no feed waits on the database. A failed save is
/// logged and the next one goes on; a lost connection is opened again.
async fn write(mut store: Store, url: String, mut queued: mpsc::UnboundedReceiver<Batch>) {
    while let Some(batch) = queued.recv().await {
        if store.is_closed() {
            match Store::connect(&url).await {
                Ok(fresh) => store = fresh,
                Err(error) => {
                    log!("writer: {error}");
                    tokio::time::sleep(Duration::from_secs(1)).await;
                    continue;
                }
            }
        }
        if let Err(error) = store.save(&batch).await {
            log!("writer: {} batch: {error}", batch.exchange.name());
        }
    }
}
