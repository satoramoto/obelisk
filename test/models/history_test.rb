require "test_helper"

# Walking a REST trade history backward a page at a time (History), against a made-up tape.
class HistoryTest < ActiveSupport::TestCase
  T = Time.utc(2026, 12, 1, 18, 0)

  def print(id, seconds)
    Print.new(key: %w[x X], at: T + seconds, price: 1.0, size: 1.0, side: "buy", trade_id: id.to_s)
  end

  def ids(pages) = pages.map { |trades| trades.map(&:trade_id) }

  # Answers like an exchange: the newest `page` trades at or before the end of `before`'s second.
  def exchange(tape, page)
    asked = []
    pages = lambda do |before|
      asked << before
      tape.select { |trade| trade.at < Time.at(before.to_i + 1).utc }.sort_by(&:at).last(page).reverse
    end
    [ pages, asked ]
  end

  test "pages back to `from`, each trade once, though a page repeats the second it ended in" do
    tape = [ print(1, 1), print(2, 3.1), print(3, 3.5), print(4, 6.9), print(5, 7), print(6, 9), print(7, 9.5) ]
    pages, asked = exchange(tape, 3)

    read = History.backward(T + 2...T + 10, page: 3, step: 1, &pages).to_a

    assert_equal [ %w[7 6 5], %w[4 3], %w[2] ], ids(read)
    assert_equal [ T + 10, T + 7, T + 3.5 ], asked
  end

  test "leaves out trades from `to` on, and stops when the exchange runs out" do
    tape = [ print(1, 4), print(2, 5), print(3, 20) ]
    pages, = exchange(tape, 5)

    read = History.backward(T...T + 10, page: 5, step: 1, &pages).to_a

    assert_equal [ %w[2 1] ], ids(read)
  end

  test "steps past an instant with more trades than a page holds, and counts it" do
    tape = [ print(1, 1), print(2, 5.1), print(3, 5.2), print(4, 5.3) ]
    pages, asked = exchange(tape, 2)
    skipped = [ 0 ]

    read = History.backward(T...T + 10, page: 2, step: 1, skipped: skipped, &pages).to_a

    assert_equal [ %w[4 3], %w[1] ], ids(read)
    assert_equal 1, skipped[0]
    assert_equal [ T + 10, T + 5.2, T + 4.2 ], asked
  end

  test "tries a failed request again, waiting longer each time, then gives up" do
    waits = []
    calls = 0
    answer = History.attempt(wait: waits.method(:<<)) { (calls += 1) < 3 ? raise(Catalog::Error, "429") : :page }

    assert_equal [ :page, [ 2, 4 ] ], [ answer, waits ]
    assert_raises(Catalog::Error) { History.attempt(wait: ->(_) {}) { raise Catalog::Error, "503" } }
  end
end
