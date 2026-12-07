require "test_helper"

class HistoryControllerTest < ActionDispatch::IntegrationTest
  AGENT = { "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }.freeze

  test "history layout reads exact source amounts, filters and paginates" do
    rows = 51.times.map do |n|
      AccountTransaction.read("a1", saved("coinbase/retail_transaction").merge("id" => "purchase#{n}"))
    end
    AccountTransaction.record!(rows)
    get root_path(layout: "History"), headers: AGENT
    assert_response :ok
    assert_select "[data-widget=history]"
    assert_select ".ob-history__table tbody tr", count: 50
    assert_select ".ob-history__amount", text: /0.001234567890123456/
    assert_select ".ob-history__footer", text: /51 records · Page 1 of 2/

    get root_path(layout: "History", "history-page": "2"), headers: AGENT
    assert_select ".ob-history__table tbody tr", count: 1
    get root_path(layout: "History", "history-side": "Sell"), headers: AGENT
    assert_select ".ob-history__table", count: 0
  end

  test "a newly imported private record invalidates the history ETag even when public feeds are idle" do
    freeze_time do
      get root_path(layout: "History"), headers: AGENT
      etag = response.headers["ETag"]
      AccountTransaction.record!([ AccountTransaction.read("a1", saved("coinbase/retail_transaction")) ])
      get root_path(layout: "History"), headers: AGENT.merge("If-None-Match" => etag)
      assert_response :ok
      assert_select ".ob-history__table tbody tr", count: 1
    end
  end
end
