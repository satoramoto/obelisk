require "test_helper"

class Account::CoinbaseTest < ActiveSupport::TestCase
  KEY = OpenSSL::PKey::EC.generate("prime256v1")
  NAME = "organizations/org-id/apiKeys/key-id".freeze

  # Answers each request with the next saved page, keeping what was asked.
  def account(*pages)
    @asked = []
    transport = lambda { |uri, request|
      @asked << [ uri, request ]
      pages.shift
    }
    Account::Coinbase.new(key_name: NAME, private_key: KEY.to_pem, transport: transport, pause: ->(_) {})
  end

  test "saves every spot fill exactly, with its fee and the base for a fill sized in the quote" do
    assert_equal 2, account(saved("coinbase/historical_fills")).sync!
    buy, sell = Fill.where(venue: "coinbase").chronological

    assert_equal [ "buy", BigDecimal("0.0105"), BigDecimal("95000"), BigDecimal("3.99") ],
                 [ buy.side, buy.quantity, buy.price, buy.fee ]
    assert_equal Time.utc(2026, 11, 20, 15, 4, 5.123456r), buy.executed_at
    assert_equal [ "sell", BigDecimal("0.005") ], [ sell.side, sell.quantity ]
    assert_equal "22222-2222222-22222222", buy.fill_id
    assert_equal "TAKER", buy.message["liquidity_indicator"]
  end

  test "a second sync starts at the newest fill saved and adds only what is new" do
    account(saved("coinbase/historical_fills")).sync!

    assert_equal 0, account(saved("coinbase/historical_fills")).sync!
    assert_includes @asked.first.first.query, "start_sequence_timestamp=2026-11-25T09%3A30%3A00.000000Z"
  end

  test "follows the cursor until a page has none" do
    first = saved("coinbase/historical_fills").merge("cursor" => "next-page")
    last = { "fills" => [], "cursor" => "" }
    account(first, last).sync!

    assert_equal 2, @asked.size
    assert_includes @asked.last.first.query, "cursor=next-page"
    assert_includes @asked.first.first.query, "product_types=SPOT"
  end

  test "each request carries an ES256 JWT for its method and path that the key's public half verifies" do
    account(saved("coinbase/historical_fills")).sync!
    token = @asked.first.last["Authorization"].delete_prefix("Bearer ")
    header, claims, signature = token.split(".").map { |part| Base64.urlsafe_decode64(part + ("=" * (-part.size % 4))) }

    assert_equal [ "ES256", NAME ], JSON.parse(header).values_at("alg", "kid")
    assert_equal "GET api.coinbase.com/api/v3/brokerage/orders/historical/fills", JSON.parse(claims)["uri"]
    assert_equal [ NAME, "cdp" ], JSON.parse(claims).values_at("sub", "iss")
    der = OpenSSL::ASN1::Sequence.new(signature.unpack("a32a32").map do |n|
      OpenSSL::ASN1::Integer.new(OpenSSL::BN.new(n, 2))
    end)
    assert KEY.verify("SHA256", der.to_der, token.rpartition(".").first)
  end

  test "reads the key as Coinbase gives it, or as two variables, and nothing without one" do
    json = JSON.generate("name" => NAME, "privateKey" => KEY.to_pem.gsub("\n", "\\n"))

    assert_equal "coinbase", Account::Coinbase.from_env("COINBASE_KEY" => json).venue
    assert Account::Coinbase.from_env("COINBASE_KEY_NAME" => NAME, "COINBASE_PRIVATE_KEY" => KEY.to_pem)
    assert_nil Account::Coinbase.from_env({})
  end

  test "an Ed25519 key, which Coinbase's APIs refuse, is said so plainly" do
    error = assert_raises(Account::Error) do
      Account::Coinbase.new(key_name: NAME, private_key: Base64.strict_encode64("x" * 64))
    end

    assert_match "signature algorithm ECDSA", error.message
  end
end
