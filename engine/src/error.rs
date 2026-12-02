//! Everything that can go wrong, as one type, so every step that can fail says so in its signature.

use std::fmt;

#[derive(Debug)]
pub enum Error {
    /// An exchange sent something we cannot read.
    Parse(String),
    /// The exchange skipped a message: the book may be wrong, so the connection starts again.
    Gap { expected: u64, got: u64 },
    /// Nothing heard for this many seconds.
    Stale(u64),
    /// The WebSocket failed or closed.
    Socket(String),
    /// PostgreSQL refused or failed.
    Database(String),
    /// The engine was started wrongly (an unknown exchange, a bad DATABASE_URL).
    Config(String),
}

impl fmt::Display for Error {
    fn fmt(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Error::Parse(why) => write!(formatter, "parse: {why}"),
            Error::Gap { expected, got } => write!(formatter, "gap: expected message {expected}, got {got}"),
            Error::Stale(seconds) => write!(formatter, "stale: no message in {seconds} seconds"),
            Error::Socket(why) => write!(formatter, "socket: {why}"),
            Error::Database(why) => write!(formatter, "database: {why}"),
            Error::Config(why) => write!(formatter, "config: {why}"),
        }
    }
}

impl std::error::Error for Error {}

impl From<tokio_postgres::Error> for Error {
    fn from(error: tokio_postgres::Error) -> Error {
        Error::Database(error.to_string())
    }
}

impl From<tokio_tungstenite::tungstenite::Error> for Error {
    fn from(error: tokio_tungstenite::tungstenite::Error) -> Error {
        Error::Socket(error.to_string())
    }
}

impl From<serde_json::Error> for Error {
    fn from(error: serde_json::Error) -> Error {
        Error::Parse(error.to_string())
    }
}
