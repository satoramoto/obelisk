require "test_helper"

class MarketTest < ActiveSupport::TestCase
  test "config/markets.yml names every exchange's markets" do
    configured = Market.configured

    assert_equal Exchange::NAMES.sort, configured.keys.sort
    assert_includes configured["kraken"], "BTC/USD"
  end

  test "watch! makes a row a market, with the pair its exchange reads, once" do
    exchanges = [ Exchange::Coinbase.new(%w[BTC-USD ETH-USD]), Exchange::Kraken.new(%w[BTC/USD]),
                  Exchange::CryptoCom.new(%w[BTC_USDT]) ]
    2.times { Market.watch!(exchanges) }

    assert_equal [ %w[coinbase BTC-USD BTC USD], %w[coinbase ETH-USD ETH USD], %w[cryptocom BTC_USDT BTC USDT],
                   %w[kraken BTC/USD BTC USD] ],
                 Market.order(:exchange, :symbol).pluck(:exchange, :symbol, :base, :quote)
    assert_equal 2, Market.trading("btc", "usd").count
  end

  test "ids_by_key maps the tape's keys to rows" do
    Market.watch!([ Exchange::Kraken.new(%w[BTC/USD]) ])

    assert_equal({ %w[kraken BTC/USD] => Market.sole.id }, Market.ids_by_key)
  end
end
