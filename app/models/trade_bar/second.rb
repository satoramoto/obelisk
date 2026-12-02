# One market's trades in one second (trade_bars_1s, Timescale).
class TradeBar::Second < TradeBar
  self.table_name = "trade_bars_1s"
end
