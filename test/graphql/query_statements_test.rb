require "test_helper"

# The query API's statement budget (opal: plane/app/graphql/README.md): a list costs the same
# statements however many rows it holds.
class QueryStatementsTest < ActiveSupport::TestCase
  def statements(&block)
    seen = []
    counter = lambda { |*, payload|
      unless payload[:name] == "SCHEMA" || payload[:sql].match?(/\A(BEGIN|COMMIT|SAVEPOINT|RELEASE)/)
        seen << payload[:sql]
      end
    }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    seen
  end

  def markets_with_tickers(symbols)
    ids = watch([ Exchange::Kraken.new(symbols) ])
    Ticker.record!(symbols.map { |symbol| Tick.new(key: [ "kraken", symbol ], at: Time.current, bid: 1.0) }, ids: ids)
  end

  test "markets with their tickers are one statement, for two markets or twenty" do
    markets_with_tickers(%w[A/USD B/USD])
    few = statements { Graph::Schema.execute("{ markets { symbol ticker { bid } } }") }
    markets_with_tickers((1..20).map { |n| "C#{n}/USD" })
    many = statements { Graph::Schema.execute("{ markets { symbol ticker { bid } } }") }

    assert_equal 1, few.size
    assert_equal few.size, many.size
  end

  test "a pair with its markets, best prices and both sides of its book is two statements" do
    markets_with_tickers(%w[BTC/USD])
    used = statements { Graph::Schema.execute("{ pair(base: \"BTC\", quote: \"USD\") { bestBid { price } markets { ticker { bid } } bids { price } asks { price } } }") }

    assert_equal 2, used.size
  end

  test "a pair's signals, bars and spreads are a few statements on PostgreSQL, and none on SQLite" do
    ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
    now = Time.current.change(usec: 0)
    Trade.record!((1..20).map do |n|
      Print.new(key: n.even? ? %w[coinbase BTC-USD] : %w[kraken BTC/USD], at: now - n, price: 100.0 + n, size: 1.0,
                side: "buy", trade_id: n.to_s)
    end, ids: ids)
    from = (now - 1.hour).iso8601
    query = "{ pair(base: \"BTC\", quote: \"USD\") { signals(window: 60) { vwap venues { exchange premiumBps } " \
            "cross { edgeBps } } bars(size: \"1s\", from: \"#{from}\") { exchange vwap } " \
            "spreads(from: \"#{from}\") { crossedSeconds } } }"
    result = nil
    used = statements { result = Graph::Schema.execute(query).to_h }

    pair = result.dig("data", "pair")
    if Timescale.enabled?
      assert_equal 5, used.size # signals: bars, cross; bars: bars, markets; spreads
      assert_equal %w[coinbase kraken], pair.dig("signals", "venues").map { |venue| venue["exchange"] }.sort
      assert_equal 20, pair["bars"].size
    else
      assert_empty used
      assert_equal({ "signals" => nil, "bars" => [], "spreads" => [] }, pair)
    end
  end

  test "the schema documents every field it gives" do
    objects = Graph::Schema.types.values.select { |type| type.kind.object? && !type.introspection? }
    undocumented = objects.flat_map do |type|
      type.fields.values.reject(&:description).map { |field| "#{type.graphql_name}.#{field.graphql_name}" }
    end

    assert_empty undocumented - %w[Market.id Feed.exchange VenueSize.exchange Best.exchange Pair.base Pair.quote]
  end
end
