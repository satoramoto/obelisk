# One market's trades in one minute (trade_bars_1m, Timescale).
class TradeBar::Minute < TradeBar
  self.table_name = "trade_bars_1m"
end
