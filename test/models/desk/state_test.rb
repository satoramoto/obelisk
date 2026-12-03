require "test_helper"

class Desk::StateTest < ActiveSupport::TestCase
  SYMBOLS = %w[BTC-USD ETH-USD SOL-USD].freeze

  test "a widget follows its link group's market, and the groups start on different markets" do
    state = Desk::State.new({}, SYMBOLS)

    assert_equal %w[amber BTC-USD], [ state.link("chart"), state.symbol("chart") ]
    assert_equal "BTC-USD", state.symbol("compare")
    assert_equal "ETH-USD", Desk::State.new({ "chart-link" => "violet" }, SYMBOLS).symbol("chart")
  end

  test "picking a market for a group moves every widget in it" do
    state = Desk::State.new({ "group-amber" => "SOL-USD" }, SYMBOLS)

    assert_equal(%w[SOL-USD SOL-USD BTC-USD], %w[chart book compare].map { |widget| state.symbol(widget) })
  end

  test "a widget in no group keeps its own market" do
    state = Desk::State.new({ "book-link" => "none", "book-symbol" => "ETH-USD", "group-amber" => "SOL-USD" }, SYMBOLS)

    assert_equal "ETH-USD", state.symbol("book")
  end

  test "what it does not understand falls back to the default" do
    state = Desk::State.new({ "chart-link" => "red", "group-amber" => "DOGE-USD", "chart-interval" => "2m" }, SYMBOLS)

    assert_equal %w[amber BTC-USD], [ state.link("chart"), state.symbol("chart") ]
    assert_equal "1m", state.tab("chart-interval", %w[1m 5m])
  end

  test "one widget may fill the Desk, and one may have its menu open" do
    state = Desk::State.new({ "expand" => "chart", "menu" => "book" }, SYMBOLS)

    assert_equal %w[chart book], [ state.expanded, state.menu ]
    unknown = Desk::State.new({ "expand" => "browse", "menu" => "nope" }, SYMBOLS)

    assert_equal [ nil, nil ], [ unknown.expanded, unknown.menu ]
  end
end
