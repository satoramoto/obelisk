require "test_helper"

class DeskTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 1, 12, 0)
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
    Ticker.record!([ Tick.new(key: %w[coinbase BTC-USD], at: @now, bid: 109.0, ask: 111.0, last: 110.0),
                     Tick.new(key: %w[kraken BTC/USD], at: @now - 1, bid: 108.0, ask: 112.0, last: 109.0) ], ids: @ids)
    Candle.create!([ minute(%w[coinbase BTC-USD], 90, 100.0), minute(%w[coinbase BTC-USD], 30, 105.0),
                     minute(%w[coinbase ETH-USD], 30, 50.0) ])
    book(%w[coinbase BTC-USD], bids: [ [ 109.0, 3.0 ] ], asks: [ [ 111.0, 1.0 ] ])
    book(%w[kraken BTC/USD], bids: [ [ 108.0, 1.0 ] ], asks: [ [ 112.0, 3.0 ] ])
  end

  def minute(key, ago, close)
    { market_id: @ids.fetch(key), interval: 60, opened_at: @now - ago.minutes, open: close, high: close, low: close,
      close: close, volume: 1.0, trades: 1 }
  end

  def book(key, bids:, asks:)
    change = BookChange.new(key: key, at: @now, snapshot: true, bids:, asks:)
    BookSnapshot.record!([ [ key, OrderBook.new.apply(change) ] ], ids: @ids)
  end

  def desk(params = {}) = Desk.new(params, now: @now)

  test "the strip and watchlist quote each pair's latest last and its change since its first candle of the day" do
    btc = desk.watchlist[:rows].first

    assert_equal [ "BTC-USD", "Bitcoin", 110.0 ], btc.values_at(:symbol, :name, :last)
    assert_in_delta 10.0, btc[:change]
    assert_equal [ 100.0, 105.0 ], btc[:spark]
    assert_equal %w[BTC-USD ETH-USD], desk.strip[:markets].pluck(:symbol)
  end

  test "the strip and watchlist show the exchange's own 24h change once its ticker has one" do
    Ticker.record!([ Tick.new(key: %w[coinbase BTC-USD], at: @now, last: 110.0, change_24h: 4.2) ], ids: @ids)

    assert_in_delta 4.2, desk.watchlist[:rows].first[:change]
  end

  test "the book merges every venue's levels, with each venue's share of the size shown" do
    book = desk.book

    assert_equal [ [ 112.0, 3.0 ], [ 111.0, 1.0 ] ], book[:asks]
    assert_equal [ [ 109.0, 3.0 ], [ 108.0, 1.0 ] ], book[:bids]
    assert_equal({ CB: 50, KR: 50, CDC: 0, GT: 0 }, book[:mix])
    assert_equal [ [ 112.0, 3.0 ] ], desk("book-venue" => "KR").book[:asks]
  end

  test "the chart follows the amber group to the market picked" do
    chart = desk("group-amber" => "ETH-USD", "chart-interval" => "1H").chart

    assert_equal %w[ETH-USD 1H], chart.values_at(:symbol, :interval)
    assert_equal [ 50.0 ], chart[:candles].pluck(:close)
  end

  test "recent trades merge the pair's exchanges, newest first, with each venue's code" do
    trade = ->(key, ago, side, id) { Print.new(key:, at: @now - ago, price: 110.0, size: 1.0, side:, trade_id: id) }
    Trade.record!([ trade.call(%w[coinbase BTC-USD], 2, "sell", "a"), trade.call(%w[kraken BTC/USD], 1, "buy", "b") ],
                  ids: @ids)
    rows = desk.trades[:trades]

    assert_equal([ %w[KR 11:59:59 buy], %w[CB 11:59:58 sell] ], rows.map { |t| t.values_at(:venue, :time, :side) })
    assert desk("trades-filter" => "≥ $50k").trades[:large_only]
  end

  test "the app bar says which venues' feeds are connected and heard lately" do
    heard = ->(ago) { Tape::FeedNews.new(state: "connected", last_message_at: @now - ago, messages: 1, reconnects: 0, gaps: 0) }
    Feed.record!({ "coinbase" => heard.call(5), "kraken" => heard.call(60) })

    assert_equal %w[CB], desk.app_bar[:connected]
  end

  test "every widget draws from what the desk reads" do
    d = desk
    { AppBar: d.app_bar, MarketStrip: d.strip, Watchlist: d.watchlist, PriceChart: d.chart, MarketCompare: d.compare,
      PositionsBalances: d.positions, OrderBook: d.book, RecentTrades: d.trades }.each do |name, props|
      widget = "Widgets::#{name}".constantize
      assert_predicate widget.html(props), :present?
    end
  end

  test "the Arbitrage layout shows the amber market's coin across exchanges, in widgets it can draw" do
    book(%w[kraken BTC/USD], bids: [ [ 113.0, 20.0 ] ], asks: [ [ 114.0, 20.0 ] ])
    book(%w[coinbase BTC-USD], bids: [ [ 109.0, 20.0 ] ], asks: [ [ 111.0, 20.0 ] ])
    Dislocation.track!(bases: %w[BTC], fees: Arbitrage::Fees.new("coinbase" => 0, "kraken" => 0), now: @now)
    d = desk("layout" => "Arbitrage", "edge-size" => "$1k", "lean-band" => "1%")

    assert_predicate d.state, :arbitrage?
    assert_equal "Arbitrage", d.app_bar[:layout]
    assert_equal [ %w[CB KR], "BTC" ], [ d.edge[:venues].pluck(:venue), d.edge[:symbol] ]
    assert_equal({ size: 1000, buy: "CB", sell: "KR" }, d.edge[:routes].first.slice(:size, :buy, :sell))
    assert_equal([ %w[CB KR] ], d.gaps[:gaps].map { |gap| gap.values_at(:buy, :sell) })
    assert_equal "1%", d.lean[:band]
    { EdgeLadder: d.edge, GapLog: d.gaps, BookLean: d.lean, OrderBook: d.arbitrage_book }.each do |name, props|
      assert_predicate "Widgets::#{name}".constantize.html(props), :present?
    end
  end

  test "an unknown layout falls back to the Desk" do
    assert_equal "Desk", desk("layout" => "Nope").state.layout
  end

  test "the pair browser is closed until asked for, then shows the catalog with what is watched" do
    Listing.list!("kraken", [ { symbol: "ETH/USD", base: "ETH", quote: "USD", name: nil },
                              { symbol: "XRP/USD", base: "XRP", quote: "USD", name: nil } ])

    assert_nil desk.browser
    browser = desk("browse" => "open", "browse-quote" => "USD")

    assert_equal([ [ "ETH-USD", true ], [ "XRP-USD", false ] ],
                 browser.browser[:rows].map { |row| row.values_at(:symbol, :watched) })
    assert_match(/\A2 pairs · catalog read \d\d:\d\d UTC\z/, browser.browser[:note])
  end
end
