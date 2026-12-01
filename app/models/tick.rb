# An exchange's ticker, in one shape whichever exchange sent it: the top of the book and the last
# trade price of one market at `at`. `key` is [exchange, symbol], the exchange's own symbol.
# `change_24h` is the exchange's own 24h price change, in percent. Any figure the exchange did not send
# is nil.
Tick = Data.define(:key, :at, :bid, :bid_size, :ask, :ask_size, :last, :volume_24h, :change_24h) do
  def initialize(key:, at:, bid: nil, bid_size: nil, ask: nil, ask_size: nil, last: nil, volume_24h: nil,
                 change_24h: nil)
    super
  end
end
