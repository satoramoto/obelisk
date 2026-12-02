require "test_helper"

class Tape::WriterTest < ActiveSupport::TestCase
  MINUTE = Time.utc(2026, 12, 1, 18, 30)

  setup do
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]) ])
    @key = %w[coinbase BTC-USD]
  end

  def batch(tape, at) = tape.drain(at)

  test "saves a drain's tickers, books, bars, trades, quotes and feed counts" do
    tape = Tape.new
    tape.connected("coinbase", at: MINUTE)
    tape.heard("coinbase", [
                 Tick.new(key: @key, at: MINUTE, bid: 99.0, ask: 101.0, last: 100.0),
                 BookChange.new(key: @key, at: MINUTE, snapshot: true, bids: [ [ 99.0, 2.0 ] ],
                                asks: [ [ 101.0, 1.0 ] ]),
                 Print.new(key: @key, at: MINUTE + 1, price: 100.0, size: 0.5, side: "buy", trade_id: "1")
               ], at: MINUTE + 1)

    Tape::Writer.new(ids: @ids).write(tape.drain(MINUTE + 2), now: MINUTE + 2)

    market = Market.find_by!(exchange: "coinbase", symbol: "BTC-USD")
    assert_equal [ 99.0, 101.0, 100.0 ], [ market.ticker.bid, market.ticker.ask, market.ticker.last ]
    assert_equal [ [ [ 99.0, 2.0 ] ], [ [ 101.0, 1.0 ] ] ], [ market.book_snapshot.bids, market.book_snapshot.asks ]
    assert_equal [ [ "1", "buy", 100.0, 0.5, MINUTE + 1 ] ],
                 market.trades.pluck(:trade_id, :side, :price, :size, :traded_at)
    candle = market.candles.sole
    assert_equal [ 60, MINUTE, 100.0, 0.5, 1, 99.0 ],
                 [ candle.interval, candle.opened_at, candle.close, candle.volume, candle.trades, candle.bid_close ]
    assert_equal [ [ MINUTE + 2, 99.0, 101.0 ] ], market.quotes.pluck(:sampled_at, :bid, :ask)
    assert_equal([ "connected", 1, MINUTE + 1 ], Feed.find_by!(exchange: "coinbase").then do |feed|
      [ feed.state, feed.messages, feed.last_message_at ]
    end)
  end

  test "a feed's counts add up across drains and its times move on" do
    writer = Tape::Writer.new(ids: @ids)
    tape = Tape.new
    tape.heard("coinbase", [], at: MINUTE)
    writer.write(tape.drain(MINUTE + 1))
    tape.failed("coinbase", RuntimeError.new("reset"), at: MINUTE + 2)
    tape.heard("coinbase", [], at: MINUTE + 3)
    writer.write(tape.drain(MINUTE + 4))

    feed = Feed.find_by!(exchange: "coinbase")
    assert_equal [ 2, 1, MINUTE + 3, "RuntimeError: reset" ],
                 [ feed.messages, feed.reconnects, feed.last_message_at, feed.last_error ]
  end

  test "a bar written again replaces itself" do
    writer = Tape::Writer.new(ids: @ids)
    tape = Tape.new
    tape.record(Print.new(key: @key, at: MINUTE + 1, price: 100.0, size: 1.0, side: "buy", trade_id: "1"))
    writer.write(tape.drain(MINUTE + 2))
    tape.record(Print.new(key: @key, at: MINUTE + 30, price: 105.0, size: 1.0, side: "buy", trade_id: "2"))
    writer.write(tape.drain(MINUTE + 31))

    candle = Candle.sole
    assert_equal [ 100.0, 105.0, 105.0, 2.0, 2 ],
                 [ candle.open, candle.high, candle.close, candle.volume, candle.trades ]
  end

  test "its thread writes what is queued before it stops" do
    writer = Tape::Writer.new(ids: @ids).start
    tape = Tape.new
    tape.record(Tick.new(key: @key, at: MINUTE, bid: 99.0))
    writer << tape.drain(MINUTE + 1)
    writer.stop

    assert_equal 1, writer.written
    assert_in_delta 99.0, Ticker.sole.bid, 0
  end
end
