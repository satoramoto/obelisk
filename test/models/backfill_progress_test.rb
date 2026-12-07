require "test_helper"

class BackfillProgressTest < ActiveSupport::TestCase
  test "exchange readers serialize progress while a database save yields to another fiber" do
    at = Time.utc(2026, 12, 1, 18, 32, 20)
    exchanges = [ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ]
    coinbase = JSON.generate(trades: [ { trade_id: "1", product_id: "BTC-USD", price: "100", size: "1",
                                         side: "BUY", time: at.iso8601 } ])
    kraken = JSON.generate(error: [], result: { XXBTZUSD: [ [ "100", "1", at.to_f, "b", "m", "", 1 ] ], last: "0" })
    get = ->(url) { URI(url).host == "api.kraken.com" ? kraken : coinbase }
    # Real SQLite writes can yield while waiting for the live feeds' writer. Hold the progress row
    # dirty across that yield to reproduce readers entering with_lock on the same shared instance.
    yielding_save = -> { sleep 0.001 if Fiber.scheduler }
    BackfillRun.set_callback(:save, :before, yielding_save)

    results = Backfill.new(exchanges, from: at - 60, to: at + 60, get: get, pause: ->(_) {}, trades: false,
                                      refresh: false).run
    run = BackfillRun.latest
    assert_equal "complete", run.state
    assert_equal 2, results.size
    results.each do |result|
      row = run.markets.find { |market| market["exchange"] == result.exchange }
      assert_nil result.error
      assert_equal "complete", row["state"]
      assert_equal 1, row["trades"]
      assert_equal 1, row["minutes"]
    end
  ensure
    BackfillRun.skip_callback(:save, :before, yielding_save)
  end
end
