//! Obelisk's engine: the exchange feeds, headless, as one binary (docs/engine.md). Rails is the
//! application on top; the two meet in PostgreSQL.

pub mod book;
pub mod coinbase;
pub mod error;
pub mod event;
pub mod money;
pub mod store;
pub mod stream;
pub mod tape;
pub mod venue;

/// A line on stderr with the time: what a node's service manager keeps as its log.
#[macro_export]
macro_rules! log {
    ($($line:tt)*) => {
        eprintln!("{} {}", chrono::Utc::now().format("%Y-%m-%dT%H:%M:%S%.3fZ"), format!($($line)*))
    };
}
