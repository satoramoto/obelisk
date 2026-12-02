//! Money as types. A price, a quantity and what they come to together are different things, so each is
//! its own type over an exact decimal: adding a price to a quantity does not compile, and a price times
//! a quantity is a Notional. Every one is read from the exchange's own string, never from a float.

use std::fmt;
use std::ops::{Add, Mul};
use std::str::FromStr;

use rust_decimal::Decimal;
use rust_decimal::prelude::ToPrimitive;

use crate::error::Error;

/// What one unit of the base costs in the quote currency (BTC-USD at 96512.33 dollars). Never negative.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Price(Decimal);

/// An amount of the base currency (0.015 BTC). Never negative; zero takes a level out of a book.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Default)]
pub struct Qty(Decimal);

/// A price times a quantity, in the quote currency (what a trade was worth).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Default)]
pub struct Notional(Decimal);

/// A percentage as the exchange sent it (Coinbase's 24h change, 1.2345 meaning 1.2345%). May be negative.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Percent(Decimal);

/// Which side of the book a trade took, as the exchange reports it (docs/feeds.md says whose side).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Side {
    Buy,
    Sell,
}

impl Price {
    pub fn parse(text: &str) -> Result<Price, Error> {
        non_negative(text, "price").map(Price)
    }
}

impl Qty {
    pub fn parse(text: &str) -> Result<Qty, Error> {
        non_negative(text, "quantity").map(Qty)
    }

    pub fn is_zero(self) -> bool {
        self.0.is_zero()
    }
}

impl Percent {
    pub fn parse(text: &str) -> Result<Percent, Error> {
        decimal(text, "percent").map(Percent)
    }
}

impl Side {
    /// "buy" or "sell", as the trades table keeps it.
    pub fn as_str(self) -> &'static str {
        match self {
            Side::Buy => "buy",
            Side::Sell => "sell",
        }
    }
}

impl Mul<Qty> for Price {
    type Output = Notional;

    fn mul(self, qty: Qty) -> Notional {
        Notional(self.0 * qty.0)
    }
}

impl Add for Qty {
    type Output = Qty;

    fn add(self, other: Qty) -> Qty {
        Qty(self.0 + other.0)
    }
}

impl Add for Notional {
    type Output = Notional;

    fn add(self, other: Notional) -> Notional {
        Notional(self.0 + other.0)
    }
}

/// The one way out of a decimal into a float: the market data tables Rails made keep floats
/// (docs/engine.md, "Sharing types"). Called only where the store writes those columns.
pub trait ToFloatColumn {
    fn to_float_column(self) -> f64;
}

macro_rules! to_float_column {
    ($($money:ty),*) => {$(
        impl ToFloatColumn for $money {
            fn to_float_column(self) -> f64 {
                self.0.to_f64().unwrap_or(f64::NAN)
            }
        }
    )*};
}

to_float_column!(Price, Qty, Notional, Percent);

impl fmt::Display for Price {
    fn fmt(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
        self.0.fmt(formatter)
    }
}

impl fmt::Display for Qty {
    fn fmt(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
        self.0.fmt(formatter)
    }
}

fn decimal(text: &str, what: &str) -> Result<Decimal, Error> {
    Decimal::from_str(text).map_err(|_| Error::Parse(format!("{what} {text:?} is not a decimal")))
}

fn non_negative(text: &str, what: &str) -> Result<Decimal, Error> {
    let value = decimal(text, what)?;
    if value.is_sign_negative() && !value.is_zero() {
        return Err(Error::Parse(format!("{what} {text:?} is negative")));
    }
    Ok(value)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_exchanges_strings_exactly() {
        assert_eq!(Price::parse("96512.33").unwrap().to_string(), "96512.33");
        assert_eq!(Qty::parse("0.41250000").unwrap().to_string(), "0.41250000");
    }

    #[test]
    fn a_price_times_a_quantity_is_a_notional() {
        let notional = Price::parse("96512.34").unwrap() * Qty::parse("0.015").unwrap();
        assert_eq!(notional, Notional(Decimal::from_str("1447.6851").unwrap()));
    }

    #[test]
    fn refuses_what_is_not_money() {
        assert!(Price::parse("-1").is_err());
        assert!(Qty::parse("abc").is_err());
        assert!(Price::parse("").is_err());
    }
}
