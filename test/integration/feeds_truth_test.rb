require "test_helper"

# The pipeline's exactness test (AGENTS.md, "Data pipelines"): each exchange's saved messages go
# through the real feeds process (its reactor, streams, tape and writer thread) and out of the query
# API, and every figure must equal the message's value exactly.
class FeedsTruthTest < ActionDispatch::IntegrationTest
  NOW = Time.utc(2026, 12, 1, 18, 30, 45)

  # A fixed time, and real rests: under the reactor a rest is what lets the other fibers run.
  class StillClock < Feed::Clock
    def now = NOW
  end

  MESSAGES = {
    "wss://advanced-trade-ws.coinbase.com" => %w[coinbase/ticker coinbase/l2_snapshot coinbase/l2_update
                                                 coinbase/market_trades coinbase/heartbeats],
    "wss://ws.kraken.com/v2" => %w[kraken/ticker kraken/book_snapshot kraken/book_update kraken/trade kraken/heartbeat],
    "wss://stream.crypto.com/exchange/v1/market" => %w[cryptocom/heartbeat cryptocom/ticker cryptocom/book_snapshot
                                                       cryptocom/book_update cryptocom/trade]
  }.freeze

  setup do
    sockets = MESSAGES.transform_values { |names| [ FakeSocket.new(names.map { |name| saved_text(name) }) ] }
    connect = ->(url) { sockets.fetch(url).shift or raise Errno::ECONNREFUSED }
    exchanges = [ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]),
                  Exchange::CryptoCom.new(%w[BTC_USD]) ]
    Feeds.new(exchanges, connect: connect, clock: StillClock.new).run(flushes: 1)
  end

  def query(text)
    post "/graphql", params: { query: text }, as: :json
    response.parsed_body.fetch("data")
  end

  test "each exchange's ticker is its last message's figures" do
    fields = "exchange ticker { bid bidSize ask askSize last volume24h }"
    markets = query("{ pair(base: \"btc\", quote: \"usd\") { markets { #{fields} } } }")
              .dig("pair", "markets").to_h do |market|
      [ market["exchange"], market["ticker"].values ]
    end

    assert_equal({
                   "coinbase" => [ 96_512.33, 0.4125, 96_512.34, 0.02, 96_512.34, 8012.45218734 ],
                   "cryptocom" => [ 96_498.1, 0.31, 96_499.0, 0.2, 96_498.5, 2301.5024 ],
                   "kraken" => [ 96_501.1, 0.8, 96_501.2, 1.25, 96_501.2, 1532.0115 ]
                 }, markets)
  end

  test "the best bid and ask across exchanges, and whose they are" do
    best = "bestBid { price exchange } bestAsk { price exchange }"
    pair = query("{ pair(base: \"BTC\", quote: \"USD\") { #{best} } }")["pair"]

    assert_equal({ "price" => 96_512.33, "exchange" => "coinbase" }, pair["bestBid"])
    assert_equal({ "price" => 96_499.0, "exchange" => "cryptocom" }, pair["bestAsk"])
  end

  test "the aggregated book is every exchange's book after its updates, level by level" do
    pair = query(<<~GRAPHQL)["pair"]
      { pair(base: "BTC", quote: "USD") { bids(levels: 10) { price size venues { exchange size } } asks(levels: 3) { price size } } }
    GRAPHQL

    assert_equal([ 96_512.33, 96_501.1, 96_498.1, 96_495.0, 96_490.0 ], pair["bids"].map { |level| level["price"] })
    assert_equal [ { "exchange" => "coinbase", "size" => 0.4125 } ], pair["bids"].first["venues"]
    assert_equal([ [ 96_499.0, 0.2 ], [ 96_501.2, 1.25 ], [ 96_503.0, 0.6 ] ], pair["asks"].map do |level|
      level.values_at("price", "size")
    end)
  end

  test "trades build each market's minute candle" do
    candles = query(<<~GRAPHQL)["candles"]
      { candles(exchange: "coinbase", symbol: "BTC-USD", from: "2026-12-01T18:00:00Z", to: "2026-12-01T19:00:00Z") {
          openedAt open high low close volume trades } }
    GRAPHQL

    assert_equal [ { "openedAt" => "2026-12-01T18:30:00Z", "open" => 96_512.34, "high" => 96_520.0, "low" => 96_512.34,
                     "close" => 96_520.0, "volume" => 0.115, "trades" => 2 } ], candles
  end

  test "each feed's reading: connected, when it last heard, and how many messages" do
    feeds = query("{ feeds { exchange state lastMessageAt messages } }")["feeds"]

    assert_equal([ [ "coinbase", 5 ], [ "cryptocom", 5 ], [ "kraken", 5 ] ], feeds.map do |feed|
      feed.values_at("exchange", "messages")
    end)
    assert(feeds.all? { |feed| feed["lastMessageAt"] == "2026-12-01T18:30:45Z" })
  end
end
