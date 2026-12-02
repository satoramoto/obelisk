# One market's trades in one hour (trade_bars_1h, Timescale).
class TradeBar::Hour < TradeBar
  self.table_name = "trade_bars_1h"
end
