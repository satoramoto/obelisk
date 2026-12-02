//! One exchange's feed (Ruby: Feed::Stream and Feeds#follow): connect, subscribe, read each message
//! into the Tape, drain it to the writer once a second, and move to what the watchlist names without
//! reconnecting. A connection that fails, goes quiet for STALE seconds or skips a message is dropped,
//! and the next one starts from fresh snapshots after a back-off.

use std::time::Duration;

use chrono::Utc;
use futures_util::{SinkExt, StreamExt};
use serde_json::Value;
use tokio::net::TcpStream;
use tokio::sync::{mpsc, watch};
use tokio::time::{Instant, Interval, interval, sleep, sleep_until};
use tokio_tungstenite::tungstenite::Message;
use tokio_tungstenite::{MaybeTlsStream, WebSocketStream, connect_async};

use crate::error::Error;
use crate::event::Symbol;
use crate::store::Store;
use crate::tape::{Batch, Tape};
use crate::venue::Venue;

pub const FLUSH: Duration = Duration::from_secs(1);
pub const WATCH: Duration = Duration::from_secs(2);
pub const STALE: u64 = 45;
const BACK_OFF: [u64; 6] = [1, 2, 4, 8, 15, 30];

type Socket = WebSocketStream<MaybeTlsStream<TcpStream>>;

/// Why a connection ended without failing.
enum Ended {
    Stopped,
    NothingToHear,
}

pub struct Stream {
    venue: Box<dyn Venue>,
    tape: Tape,
    symbols: Vec<Symbol>,
    watchlist: watch::Receiver<Vec<Symbol>>,
    batches: mpsc::UnboundedSender<Batch>,
    stop: watch::Receiver<bool>,
    flush: Interval,
    failures: usize,
}

impl Stream {
    pub fn new(
        venue: Box<dyn Venue>,
        watchlist: watch::Receiver<Vec<Symbol>>,
        batches: mpsc::UnboundedSender<Batch>,
        stop: watch::Receiver<bool>,
    ) -> Stream {
        let tape = Tape::new(venue.exchange(), venue.depth());
        Stream { venue, tape, symbols: Vec::new(), watchlist, batches, stop, flush: interval(FLUSH), failures: 0 }
    }

    /// Runs until told to stop, then hands on what is in hand.
    pub async fn run(mut self) {
        loop {
            let ended = if self.symbols.is_empty() { self.idle().await } else { self.session().await };
            match ended {
                Ok(Ended::Stopped) => break,
                Ok(Ended::NothingToHear) => self.failures = 0,
                Err(error) => {
                    crate::log!("{} feed: {error}", self.venue.exchange().name());
                    self.tape.failed(&error, Utc::now());
                    let back_off = BACK_OFF[self.failures.min(BACK_OFF.len() - 1)];
                    self.failures += 1;
                    if let Ended::Stopped = self.rest(Duration::from_secs(back_off)).await {
                        break;
                    }
                }
            }
        }
        self.drain();
    }

    /// With nothing to hear, waits for the watchlist to name something.
    async fn idle(&mut self) -> Result<Ended, Error> {
        loop {
            tokio::select! {
                _ = self.flush.tick() => self.drain(),
                _ = self.watchlist.changed() => {
                    self.symbols = self.watchlist.borrow_and_update().clone();
                    if !self.symbols.is_empty() {
                        return Ok(Ended::NothingToHear);
                    }
                }
                _ = self.stop.changed() => return Ok(Ended::Stopped),
            }
        }
    }

    /// Waits out a back-off, still draining once a second.
    async fn rest(&mut self, duration: Duration) -> Ended {
        let until = Instant::now() + duration;
        loop {
            tokio::select! {
                _ = sleep_until(until) => return Ended::NothingToHear,
                _ = self.flush.tick() => self.drain(),
                _ = self.stop.changed() => return Ended::Stopped,
            }
        }
    }

    async fn session(&mut self) -> Result<Ended, Error> {
        let mut socket = self.open().await?;
        let mut deadline = Instant::now() + Duration::from_secs(STALE);
        loop {
            tokio::select! {
                message = socket.next() => {
                    let message = message.ok_or_else(|| Error::Socket("closed by the exchange".into()))??;
                    self.hear(&mut socket, message).await?;
                    deadline = Instant::now() + Duration::from_secs(STALE);
                }
                _ = sleep_until(deadline) => return Err(Error::Stale(STALE)),
                _ = self.flush.tick() => self.drain(),
                _ = self.watchlist.changed() => {
                    let wanted = self.watchlist.borrow_and_update().clone();
                    if let Some(ended) = self.retune(&mut socket, wanted).await? {
                        let _ = socket.close(None).await;
                        return Ok(ended);
                    }
                }
                _ = self.stop.changed() => {
                    let _ = socket.close(None).await;
                    return Ok(Ended::Stopped);
                }
            }
        }
    }

    async fn open(&mut self) -> Result<Socket, Error> {
        self.venue.reset();
        let (mut socket, _) = connect_async(self.venue.url()).await?;
        self.tape.connected(Utc::now());
        let settle = self.venue.settle();
        if !settle.is_zero() {
            sleep(settle).await;
        }
        send(&mut socket, self.venue.subscriptions(&self.symbols)).await?;
        Ok(socket)
    }

    async fn hear(&mut self, socket: &mut Socket, message: Message) -> Result<(), Error> {
        let text = match message {
            Message::Text(text) => text,
            Message::Close(frame) => return Err(Error::Socket(format!("closed by the exchange: {frame:?}"))),
            _ => return Ok(()), // pings are answered by the socket; binary frames carry nothing we read
        };
        let message: Value = serde_json::from_str(&text)?;
        if let Some(reply) = self.venue.answer(&message) {
            send(socket, vec![reply]).await?;
        }
        let events = self.venue.read(&message)?;
        self.failures = 0;
        self.tape.heard(events, Utc::now());
        Ok(())
    }

    /// Subscribes to what was added and unsubscribes from what was removed, on the open connection.
    async fn retune(&mut self, socket: &mut Socket, wanted: Vec<Symbol>) -> Result<Option<Ended>, Error> {
        let added: Vec<Symbol> = wanted.iter().filter(|symbol| !self.symbols.contains(symbol)).cloned().collect();
        let removed: Vec<Symbol> = self.symbols.iter().filter(|symbol| !wanted.contains(symbol)).cloned().collect();
        self.symbols = wanted;
        self.tape.forget(&removed);
        if self.symbols.is_empty() {
            return Ok(Some(Ended::NothingToHear));
        }
        let mut messages = self.venue.unsubscribe(&removed);
        messages.extend(self.venue.subscribe(&added));
        send(socket, messages).await?;
        Ok(None)
    }

    fn drain(&mut self) {
        let batch = self.tape.drain(Utc::now());
        if !batch.is_empty() {
            // The writer only goes away once every stream has stopped.
            let _ = self.batches.send(batch);
        }
    }
}

async fn send(socket: &mut Socket, messages: Vec<Value>) -> Result<(), Error> {
    for message in messages {
        socket.send(Message::text(message.to_string())).await?;
    }
    Ok(())
}

/// Reads the watchlist every WATCH seconds; when what `venue`'s exchange should hear changes, adds the
/// markets it needs and then tells the stream.
pub async fn follow(store: Store, exchange: crate::event::Exchange, watchlist: watch::Sender<Vec<Symbol>>) {
    let mut every = interval(WATCH);
    loop {
        every.tick().await;
        let read = async {
            let symbols = store.watched_symbols(exchange).await?;
            if symbols != *watchlist.borrow() {
                store.add_markets(exchange, &symbols).await?;
            }
            Ok::<_, Error>(symbols)
        };
        match read.await {
            Ok(symbols) => {
                watchlist.send_if_modified(|current| {
                    let changed = *current != symbols;
                    *current = symbols;
                    changed
                });
            }
            Err(error) => crate::log!("{} watchlist: {error}", exchange.name()),
        }
        if store.is_closed() || watchlist.is_closed() {
            return;
        }
    }
}
