require "test_helper"

class PriceHistoryTest < ActiveSupport::TestCase
  MINUTE = Time.utc(2026, 12, 1, 18, 0)

  setup do
    Market.watch!([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD]) ])
    @btc, @eth = Market.order(:symbol).to_a
    { @btc => { 0 => 100.0, 1 => 110.0, 2 => 121.0 }, @eth => { 1 => 10.0, 3 => 20.0 } }.each do |market, closes|
      closes.each do |minute, close|
        market.candles.create!(interval: 60, opened_at: MINUTE + minute.minutes, open: close, high: close, low: close,
                               close: close)
      end
    end
    @history = PriceHistory.new([ @btc, @eth ], from: MINUTE, to: MINUTE + 1.hour)
  end

  test "lines the markets' closes up by minute, carrying a close forward and starting when all have one" do
    assert_equal [ [ MINUTE + 1.minute, [ 110.0, 10.0 ] ], [ MINUTE + 2.minutes, [ 121.0, 10.0 ] ],
                   [ MINUTE + 3.minutes, [ 121.0, 20.0 ] ] ],
                 @history.closes
  end

  test "log returns between rows" do
    returns = @history.returns

    assert_equal [ MINUTE + 2.minutes, MINUTE + 3.minutes ], returns.map(&:first)
    assert_in_delta Math.log(1.1), returns.first.last.first
    assert_in_delta Math.log(2), returns.last.last.last
  end
end
