require "test_helper"

class QuoteTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 1, 18, 30)

  setup do
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
  end

  def tick(key, bid: 99.0, ask: 101.0, at: NOW - 3) = Tick.new(key: key, at: at, bid: bid, bid_size: 1.0, ask: ask)

  test "saves each market's top of book once a second, the later if sampled twice, and when its exchange said it" do
    Quote.record!([ tick(%w[coinbase BTC-USD]), tick(%w[kraken BTC/USD], ask: nil), tick(%w[kraken DOGE/USD]) ],
                  sampled_at: NOW + 0.4, ids: @ids)
    Quote.record!([ tick(%w[coinbase BTC-USD], bid: 98.0) ], sampled_at: NOW + 0.9, ids: @ids)

    assert_equal [ [ "coinbase", NOW, NOW - 3, 98.0, 1.0, 101.0, nil ] ],
                 Quote.joins(:market).pluck("markets.exchange", :sampled_at, :observed_at, :bid, :bid_size, :ask,
                                            :ask_size)
  end

  test "keeps only the last fifteen minutes on SQLite; on PostgreSQL Timescale's retention policy drops them" do
    Quote.record!([ tick(%w[coinbase BTC-USD]) ], sampled_at: NOW - 16.minutes, ids: @ids)
    Quote.record!([ tick(%w[coinbase BTC-USD]) ], sampled_at: NOW, ids: @ids)
    Quote.prune!(NOW)

    assert_equal Timescale.enabled? ? 2 : 1, Quote.count
  end
end
