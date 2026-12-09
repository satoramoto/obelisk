require "test_helper"

# The arbitrage read: one coin across exchanges, and its statement budget.
class ArbitrageQueryTest < ActiveSupport::TestCase
  QUERY = "{ arbitrage(base: \"btc\") { base venues { exchange bid ask bidDepth atPar } fees { exchange bps } " \
          "routes(size: 1000) { buy sell grossBps netBps } ladder { size } gaps { buy sell peakBps netBps seconds } " \
          "lean(band: \"1%\") { exchange imbalance } leads { leader } } }".freeze

  setup do
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
    book(%w[coinbase BTC-USD], bids: [ [ 109.0, 20.0 ] ], asks: [ [ 111.0, 20.0 ] ])
    book(%w[kraken BTC/USD], bids: [ [ 113.0, 20.0 ] ], asks: [ [ 114.0, 20.0 ] ])
    Dislocation.track!(bases: %w[BTC], fees: Arbitrage::Fees.new("coinbase" => 0, "kraken" => 0))
  end

  def book(key, bids:, asks:)
    change = BookChange.new(key: key, at: Time.current, snapshot: true, bids:, asks:)
    BookSnapshot.record!([ [ key, OrderBook.new.apply(change) ] ], ids: @ids)
  end

  def statements(&block)
    seen = []
    counter = lambda { |*, payload|
      seen << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:sql].match?(/\A(BEGIN|COMMIT|SAVEPOINT)/)
    }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    seen
  end

  test "a coin's books, routes, gaps and lean across exchanges, net of the fees set" do
    result = nil
    used = statements { result = Graph::Schema.execute(QUERY).to_h }
    arbitrage = result.dig("data", "arbitrage")

    assert_nil result["errors"]
    assert_equal "BTC", arbitrage["base"]
    assert_equal %w[coinbase kraken], arbitrage["venues"].pluck("exchange")
    assert_equal({ "buy" => "coinbase", "sell" => "kraken" }, arbitrage["routes"].first.slice("buy", "sell"))
    assert_in_delta arbitrage["routes"].first["grossBps"], arbitrage["routes"].first["netBps"]
    assert_equal([ %w[coinbase kraken] ], arbitrage["gaps"].map { |gap| gap.values_at("buy", "sell") })
    assert_equal 2, arbitrage["lean"].size
    assert_equal 4, used.size, used.join("\n") # rates, books, gaps, quotes
  end

  test "the fees are the person's, and an exchange left blank has none" do
    fees = Graph::Schema.execute(QUERY).to_h.dig("data", "arbitrage", "fees").to_h { |fee| fee.values_at("exchange", "bps") }

    assert_equal({ "coinbase" => 0.0, "kraken" => 0.0, "cryptocom" => nil, "gate" => 20.0,
                   "kalshi" => nil, "polymarket" => 0.0 }, fees)
  end
end
