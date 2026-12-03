require "test_helper"

class DesksControllerTest < ActionDispatch::IntegrationTest
  test "the Desk is the root, and answers 304 while the feeds have saved nothing new" do
    get root_path,
        headers: { "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }

    assert_response :ok
    etag = response.headers["ETag"]
    get root_path,
        headers: { "If-None-Match" => etag,
                   "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }

    assert_response :not_modified
  end

  test "the pair browser opens over the Desk, and a new watch redraws it" do
    Listing.list!("kraken", [ { symbol: "SOL/USD", base: "SOL", quote: "USD", name: nil } ])
    agent = { "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }
    get root_path(browse: "open", "browse-q": "sol"), headers: agent

    assert_select ".ob-desk__overlay [data-widget=browse] .ob-pair-row[data-pair=SOL-USD] [aria-pressed=false]"
    etag = response.headers["ETag"]
    Watch.start!("SOL", "USD")
    get root_path(browse: "open", "browse-q": "sol"), headers: agent.merge("If-None-Match" => etag)

    assert_response :ok
    assert_select ".ob-pair-row[data-pair=SOL-USD] [aria-pressed=true]", text: "Watching"
  end

  test "an expanded widget fills the Desk alone, and its menu offers the watched markets" do
    Watch.start!("BTC", "USD")
    Watch.start!("ETH", "USD")
    agent = { "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }
    get root_path(expand: "book", menu: "book"), headers: agent

    assert_select ".ob-desk__main > .ob-panel", count: 1
    assert_select ".ob-desk__main > [data-widget=book][style=\"width: 1904px; height: 956px\"]"
    assert_select "[data-widget=book] [data-command=expand][aria-pressed=true][title=Restore]"
    assert_select "[data-widget=book] .ob-panel-menu .ob-panel-menu__market", count: 2
    assert_select "[data-widget=book] .ob-panel-menu .ob-panel-menu__link[aria-checked=true][data-link=amber]"

    get root_path, headers: agent

    assert_select ".ob-desk__main .ob-panel", count: 6
    assert_select ".ob-panel-menu", count: 0
  end
end
