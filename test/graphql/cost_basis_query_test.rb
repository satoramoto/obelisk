require "test_helper"

# costBasis through the query API: exact decimals as text, three strategies side by side with aliases,
# and one statement for each however many fills there are.
class CostBasisQueryTest < ActiveSupport::TestCase
  QUERY = <<~GRAPHQL.freeze
    { fifo: costBasis(strategy: FIFO) { ...basis } lifo: costBasis(strategy: LIFO) { ...basis }
      hifo: costBasis(strategy: HIFO) { ...basis } }
    fragment basis on CostBasis { strategy realized openCost openLots { quantity cost } disposals { gain term } }
  GRAPHQL

  def record_fills(count, from: 0)
    (from...(from + count)).each do |n|
      Fill.create!(venue: "coinbase", fill_id: "f#{n}", symbol: "BTC-USD", base: "BTC", quote: "USD",
                   side: n.even? ? "buy" : "sell", quantity: "0.1", price: (100 + n).to_s,
                   executed_at: Time.utc(2026, 1, 1) + n.hours, message: {})
    end
  end

  def statements(&)
    seen = []
    counter = ->(*, payload) { seen << payload[:sql] if payload[:sql].start_with?("SELECT") }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    seen
  end

  test "FIFO, LIFO and HIFO side by side, money as exact text" do
    record_fills(3) # buy 0.1 at 100, sell 0.1 at 101, buy 0.1 at 102
    result = Graph::Schema.execute(QUERY).to_h["data"]

    assert_equal "FIFO", result.dig("fifo", "strategy")
    assert_equal "0.1", result.dig("fifo", "realized")
    assert_equal [ { "quantity" => "0.1", "cost" => "10.2" } ], result.dig("hifo", "openLots")
    assert_equal [ { "gain" => "0.1", "term" => "short" } ], result.dig("lifo", "disposals")
  end

  test "each strategy is one statement, for four fills or forty" do
    record_fills(4)
    few = statements { Graph::Schema.execute(QUERY) }
    record_fills(40, from: 4)
    many = statements { Graph::Schema.execute(QUERY) }

    assert_equal 3, few.size
    assert_equal few.size, many.size
  end
end
