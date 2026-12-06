require "test_helper"

class BackfillPrioritiesTest < ActionDispatch::IntegrationTest
  test "the Desk displays progress and accepts a queue priority on the same run" do
    run = BackfillRun.begin!([ Exchange::Coinbase.new(%w[BTC-USD SOL-USD]) ],
                             from: 72.hours.ago, to: Time.current)
    get root_path(backfill: "open")
    assert_response :success
    assert_select ".ob-backfill[open]"
    assert_select ".ob-backfill-bar[data-run-id='#{run.id}']"
    post "/backfill/priorities", params: { run_id: run.id, market: "CB:SOL-USD" }
    assert_response :no_content
    assert_equal "SOL-USD", run.claim!("coinbase")
    post "/backfill/priorities", params: { run_id: run.id, market: "CB:SOL-USD" }
    assert_response :not_found
  end
end
