require "test_helper"

# Filling in a watched market's history from each exchange's public REST trades (Backfill,
# docs/backfill.md), answered with saved and made-up pages: nothing reaches the network.
class BackfillTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 1, 18, 33, 20)
  FROM = Time.utc(2026, 12, 1, 18, 29, 30)

  # Coinbase answering from a made-up tape of BTC-USD: a trade a second from FROM - 30 s to NOW, the
  # newest `limit` up to `end`, as its REST does.
  def coinbase_tape
    tape = (0..230).map { |second| coinbase_trade(1000 + second, FROM - 30 + second, 100 + second) }
    ->(url) { answer(tape, Rack::Utils.parse_query(URI(url).query)) }
  end

  def answer(tape, query)
    trades = tape.select { |trade| Time.iso8601(trade[:time]).to_i < query["end"].to_i }
    JSON.generate(trades: trades.last(query["limit"].to_i).reverse)
  end

  def coinbase_trade(id, at, price)
    { trade_id: id.to_s, product_id: "BTC-USD", price: price.to_s, size: "1", side: "BUY", time: at.iso8601(3) }
  end

  def backfill(get, **options)
    Backfill.new([ Exchange::Coinbase.new(%w[BTC-USD]) ], from: FROM, to: NOW, get: get, pause: lambda { |_|
    }, refresh: false,
                                                          **options)
  end

  test "the watched markets, over the last 72 hours by default" do
    Watch.start!("BTC", "USD")
    Listing.list!("kraken", [ { symbol: "BTC/USD", base: "BTC", quote: "USD" } ])
    backfill = Backfill.watched(now: NOW)

    assert_equal [ [], %w[BTC/USD], [], [], [], [] ], backfill.exchanges.map(&:symbols)
    assert_equal [ NOW - 72.hours, NOW ], [ backfill.from, backfill.to ]
  end

  test "what was missed: from the newest minute saved, of any market, to now" do
    market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
    other = Market.create!(exchange: "kraken", symbol: "BTC/USD", base: "BTC", quote: "USD")
    [ [ market, NOW - 5.hours ], [ other, NOW - 2.hours ] ].each do |at, opened_at|
      Candle.create!(market: at, interval: 60, opened_at: opened_at, open: 1, high: 1, low: 1, close: 1, volume: 1)
    end

    backfill = Backfill.missed(now: NOW)

    assert_equal [ NOW - 2.hours, NOW ], [ backfill.from, backfill.to ]
  end

  test "what was missed, with nothing saved yet or a gap longer than three days, is the last 72 hours" do
    assert_equal NOW - 72.hours, Backfill.missed(now: NOW).from

    market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
    Candle.create!(market: market, interval: 60, opened_at: NOW - 9.days, open: 1, high: 1, low: 1, close: 1, volume: 1)

    assert_equal NOW - 72.hours, Backfill.missed(now: NOW).from
  end

  test "progress records the real reader counters and terminal state" do
    result = backfill(coinbase_tape, trades: false).run.sole
    run = BackfillRun.latest
    assert_equal "complete", run.state
    assert_equal result.fetched, run.markets.sole["trades"]
    assert_equal result.candles, run.markets.sole["minutes"]
    assert_equal "complete", run.markets.sole["state"]
  end

  test "a whole minute of candles for each minute read, but the first and the one still open" do
    result = stub_const(Exchange::Coinbase, :HISTORY_PAGE, 50) { backfill(coinbase_tape, trades: false).run.sole }
    candles = Candle.minutes.chronological

    assert_equal [ Time.utc(2026, 12, 1, 18, 30), Time.utc(2026, 12, 1, 18, 31), Time.utc(2026, 12, 1, 18, 32) ],
                 candles.map(&:opened_at)
    assert_equal [ 160.0, 219.0, 160.0, 219.0, 60.0, 60 ],
                 candles.first.attributes.values_at("open", "high", "low", "close", "volume", "trades")
    assert_equal [ 201, 0, 3 ], [ result.fetched, result.saved, result.candles ]
    assert_nil result.error
  end

  test "Coinbase executions at the same timestamp open and close in numeric trade ID order" do
    at = Time.utc(2026, 12, 1, 18, 31)
    prints = [ [ "10", 100.0 ], [ "9", 99.0 ], [ "11", 101.0 ] ].map do |id, price|
      Print.new(key: %w[coinbase BTC-USD], at: at, price: price, size: 1.0, side: "buy", trade_id: id)
    end
    prints.permutation.each do |page|
      minutes = Backfill::Minutes.new
      page.each { |print| minutes.add([ print ]) }
      candle = minutes.bars(FROM...NOW).sole

      assert_equal [ 99.0, 101.0, 99.0, 101.0, 3.0, 3 ],
                   candle.values_at(:open, :high, :low, :close, :volume, :trades)
    end
  end

  test "a minute that already has a candle keeps it" do
    market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
    Candle.create!(market: market, interval: 60, opened_at: Time.utc(2026, 12, 1, 18, 31), open: 1, high: 1, low: 1,
                   close: 1, volume: 1)

    result = backfill(coinbase_tape, trades: false).run.sole

    assert_equal 2, result.candles
    assert_in_delta 1.0, Candle.find_by(opened_at: Time.utc(2026, 12, 1, 18, 31)).close, 0
  end

  test "an exchange that fails is reported, and what was read before it is kept" do
    calls = 0
    tape = coinbase_tape
    get = ->(url) { (calls += 1) > 1 ? raise(Catalog::Error, "api.coinbase.com answered 503") : tape.call(url) }

    result = stub_const(History, :TRIES, 1) do
      stub_const(Exchange::Coinbase, :HISTORY_PAGE, 120) { backfill(get, trades: false).run.sole }
    end

    assert_equal "Catalog::Error: api.coinbase.com answered 503", result.error
    assert_equal 120, result.fetched
    assert_match(/stopped: Catalog::Error/, result.to_s)
  end

  test "on PostgreSQL each trade is saved once, beside the feed's, and a second run adds nothing" do
    skip "trades are kept on PostgreSQL" unless Timescale.enabled?

    market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
    feed = Print.new(key: market.key, at: FROM + 100, price: 200.0, size: 1.0, side: "sell", trade_id: "1130")
    Trade.record!([ feed ], ids: { market.key => market.id })

    first = stub_const(Exchange::Coinbase, :HISTORY_PAGE, 50) { backfill(coinbase_tape).run.sole }
    again = backfill(coinbase_tape).run.sole

    assert_equal [ 201, 200, 1, 0 ], [ first.fetched, first.saved, first.known, first.same_side ]
    assert_equal [ 0, 201 ], [ again.saved, again.known ]
    assert_equal 201, Trade.of(Market.all).count
    assert_equal "sell", Trade.find_by(trade_id: "1130").side
    assert_equal 201, TradeBar::Minute.of(Market.all).sum(:trades)
  end
end
