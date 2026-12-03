require "test_helper"

class Account::KrakenTest < ActiveSupport::TestCase
  # Kraken's own worked example (docs.kraken.com, Spot REST authentication).
  SECRET = "kQH5HW/8p1uGOVjbgWA7FunAmGO8lsSUXNsu3eow76sz84Q18fWxnyRzBHCd3pd5nE9qa99HAZtuZuj6F1huXg==".freeze

  def account(*pages)
    @asked = []
    transport = lambda { |uri, request|
      @asked << [ uri, request ]
      uri.path == Account::Kraken::PAIRS ? saved("kraken/asset_pairs") : pages.shift
    }
    Account::Kraken.new(api_key: "key", private_key: SECRET, transport: transport, pause: ->(_) {})
  end

  test "signs as Kraken's worked example does" do
    body = "nonce=1616492376594&ordertype=limit&pair=XBTUSD&price=37500&type=buy&volume=1.25"

    assert_equal "4/dpxb3iT4tp/ZCVEwSnEsLxx0bqyhLpdfOpc6fn7OR8+UClSV5n9E6aSS8MPtnRfp32bAb0nmbRn6H8ndwLUQ==",
                 account.sign("/0/private/AddOrder", 1_616_492_376_594, body)
  end

  test "saves every spot trade across pages, coins by Kraken's pair names, margin trades left out" do
    assert_equal 3, account(saved("kraken/trades_history"), saved("kraken/trades_history_last")).sync!
    fills = Fill.where(venue: "kraken").chronological

    assert_equal %w[TCWJEG-FL4SZ-3FKGH6 THVRQM-33VKH-UCI7BS TZX2WK-6CMUO-RZ2ZYQ], fills.map(&:fill_id)
    assert_equal [ %w[BTC USD] ], fills.map { |fill| [ fill.base, fill.quote ] }.uniq
    assert_equal [ BigDecimal("0.01"), BigDecimal("30010"), BigDecimal("0.48016") ],
                 [ fills.first.quantity, fills.first.price, fills.first.fee ]
    assert_equal Time.at(1_688_667_769.6396r).utc, fills.first.executed_at
  end

  test "asks with a cursor, signs each request, and starts after the newest trade saved" do
    account(saved("kraken/trades_history"), saved("kraken/trades_history_last")).sync!
    first, second = @asked.drop(1).map(&:last)

    assert_includes first.body, "with_cursor=true"
    assert_includes second.body, "cursor=page-2"
    assert_equal account.sign("/0/private/TradesHistory", first.body[/nonce=(\d+)/, 1], first.body), first["API-Sign"]
    account(saved("kraken/trades_history_last")).sync!

    assert_includes @asked.last.last.body, "start=1688900000"
  end

  test "an error Kraken answers in a 200 stops the sync" do
    error = assert_raises(Account::Error) { account({ "error" => [ "EAPI:Invalid key" ] }).sync! }

    assert_match "EAPI:Invalid key", error.message
  end
end
