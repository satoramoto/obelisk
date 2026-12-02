//! What the engine needs from each exchange: where its feed is, what to send it, and how to read what
//! it sends (Ruby: the Exchange::* models). One implementation per exchange.

use std::time::Duration;

use chrono::{DateTime, Utc};
use serde_json::Value;

use crate::coinbase::Coinbase;
use crate::error::Error;
use crate::event::{Event, Exchange, Symbol};

pub trait Venue: Send {
    fn exchange(&self) -> Exchange;
    fn url(&self) -> &'static str;

    /// How long to wait after connecting before subscribing (Crypto.com asks for a second).
    fn settle(&self) -> Duration {
        Duration::ZERO
    }

    /// Levels a side the book keeps, for exchanges that do not say when one falls below the depth.
    fn depth(&self) -> Option<usize> {
        None
    }

    /// What to send on a new connection to hear `symbols`.
    fn subscriptions(&self, symbols: &[Symbol]) -> Vec<Value>;
    /// What to send on an open connection to start or stop hearing `symbols`.
    fn subscribe(&self, symbols: &[Symbol]) -> Vec<Value>;
    fn unsubscribe(&self, symbols: &[Symbol]) -> Vec<Value>;

    /// Forgets what the last connection saw (sequence numbers), as a new one opens.
    fn reset(&mut self);

    /// A reply the exchange expects to a message (Crypto.com's heartbeats), if any.
    fn answer(&self, _message: &Value) -> Option<Value> {
        None
    }

    /// One message, read into events. A missed message is `Error::Gap`.
    fn read(&mut self, message: &Value) -> Result<Vec<Event>, Error>;
}

/// The venue for an exchange, or why there is none yet.
pub fn named(exchange: Exchange) -> Result<Box<dyn Venue>, Error> {
    match exchange {
        Exchange::Coinbase => Ok(Box::new(Coinbase::default())),
        Exchange::Kraken | Exchange::CryptoCom => {
            Err(Error::Config(format!("{} is not ported to the engine yet (docs/engine.md)", exchange.name())))
        }
    }
}

/// An exchange's time, as an RFC 3339 string.
pub fn time(value: &Value) -> Result<DateTime<Utc>, Error> {
    let text = value.as_str().ok_or_else(|| Error::Parse(format!("time {value} is not a string")))?;
    DateTime::parse_from_rfc3339(text)
        .map(|time| time.with_timezone(&Utc))
        .map_err(|_| Error::Parse(format!("time {text:?} is not RFC 3339")))
}

/// A figure the exchange may leave out or send empty: None then, else parsed.
pub fn optional<T>(value: Option<&Value>, parse: fn(&str) -> Result<T, Error>) -> Result<Option<T>, Error> {
    match value.and_then(Value::as_str) {
        None | Some("") => Ok(None),
        Some(text) => parse(text).map(Some),
    }
}

/// A figure the exchange must send.
pub fn required<T>(value: Option<&Value>, what: &str, parse: fn(&str) -> Result<T, Error>) -> Result<T, Error> {
    optional(value, parse)?.ok_or_else(|| Error::Parse(format!("{what} is missing")))
}
