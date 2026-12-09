require "test_helper"

# End-to-end integration of all three automated trading foundation pillars through GraphQL:
# Kalshi catalog + prediction contracts -> Watch + TradeHistory -> event-driven Backtest -> GraphQL.
class TradingFoundationQueryTest < ActiveSupport::TestCase
  QUERY = <<~GRAPHQL.freeze
    query($runId: ID!) {
      predictionContracts(exchange: "kalshi") {
        exchange
        symbol
        eventId
        question
        outcome
        status
        settlementPrice
        market { exchange symbol assetClass }
      }
      marketHistories(exchange: "kalshi") {
        exchange
        symbol
        direction
        complete
        tradesSaved
        candlesAdded
      }
      backtestRuns(strategy: "prediction_threshold") {
        id
        strategy
        status
        split
        summary { netPnl totalReturnPct tradesCount winningTrades }
      }
      backtestRun(id: $runId) {
        id
        status
        trades { side price quantity realizedPnl executedAt }
        equityPoints { at equity drawdownPct }
      }
    }
  GRAPHQL

  test "catalog, lifetime history, binary settlement backtest, and GraphQL work together end to end" do
    # 1. Refresh Kalshi catalog from saved fixture (creates Listing + PredictionContract)
    markets_json = file_fixture("kalshi/markets.json").read
    trades_json = file_fixture("kalshi/trades.json").read
    fake_get = lambda do |url|
      if url.include?("/markets/trades") && url.include?("cursor=")
        JSON.generate({ "trades" => [], "cursor" => "" })
      elsif url.include?("/markets/trades")
        trades_json
      elsif url.include?("cursor=")
        JSON.generate({ "markets" => [], "cursor" => "" })
      else
        markets_json
      end
    end

    kalshi = Exchange.named("kalshi", [])
    Catalog.new(get: fake_get).refresh!([ kalshi ])

    contract = PredictionContract.on("kalshi").first
    assert contract, "expected Kalshi prediction contract from catalog"

    # 2. Watch the contract and read its lifetime history via TradeHistory.for_watched!
    Watch.start!(contract.symbol, "USD")
    histories = TradeHistory.for_watched!
    history = histories.find { |h| h.market.exchange == "kalshi" && h.market.symbol == contract.symbol }
    assert history, "expected TradeHistory for watched Kalshi contract"
    assert_equal "prediction", history.market.asset_class

    exchange = Exchange.named("kalshi", [ contract.symbol ])
    history.read_page!(exchange, get: fake_get)
    history.read_page!(exchange, get: fake_get)
    assert history.reload.complete?
    assert_operator history.trades_saved, :>, 0

    # Link contract to market, record a top-of-book quote, and mark resolved YES ($1.00) after the trades
    last_trade_at = history.market.trades.maximum(:traded_at)
    first_trade_at = history.market.trades.minimum(:traded_at)
    Quote.create!(market_id: history.market_id, sampled_at: first_trade_at, observed_at: first_trade_at,
                  bid: 0.60, ask: 0.62)
    contract.update!(market: history.market, status: "settled", resolved_at: last_trade_at + 10.minutes,
                     settlement_price: "1")

    # 3. Run event-driven backtest with PredictionThreshold strategy through binary settlement
    run = Backtest.run(
      strategy: "prediction_threshold",
      market_ids: [ history.market_id ],
      from_at: first_trade_at - 1.minute,
      to_at: last_trade_at + 20.minutes,
      params: { buy_below: 0.65, take_profit_above: 0.99, order_size: 10 },
      initial_cash: BigDecimal("100"),
      fee_bps: 0,
      slippage_bps: 0
    )
    assert_equal "completed", run.status

    # 4. Query all three pillars through GraphQL
    response = Graph::Schema.execute(QUERY, variables: { "runId" => run.id.to_s }).to_h
    assert_nil response["errors"], response["errors"].inspect
    data = response.fetch("data")

    contract_row = data["predictionContracts"].find { |row| row["symbol"] == contract.symbol }
    assert_equal "kalshi", contract_row["exchange"]
    assert_equal "prediction", contract_row.dig("market", "assetClass")
    assert_equal "1.0", contract_row["settlementPrice"]

    assert_equal 1, data["marketHistories"].size
    assert data["marketHistories"].first["complete"]
    assert_operator data["marketHistories"].first["tradesSaved"], :>, 0

    assert_equal 1, data["backtestRuns"].size
    assert_equal "completed", data["backtestRuns"].first["status"]

    sides = data.dig("backtestRun", "trades").map { |t| t["side"] }
    assert_includes sides, "buy"
    assert_includes sides, "settle"
    assert_operator data.dig("backtestRun", "equityPoints").size, :>=, 1
  end
end
