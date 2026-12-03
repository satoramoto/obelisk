# How each exchange's own record of a fill becomes a Fill row (docs/cost-basis.md, "Where the fills come
# from"). Each reader answers a row for Fill.record!, or nil for a record that is not a spot fill.
module Fill::Reading
  extend ActiveSupport::Concern

  class_methods do
    # A fill from Coinbase's historical fills. Only trade_type FILL is a fill; corrections and reversals
    # are left for when one is seen.
    def from_coinbase(fill)
      return unless fill["trade_type"] == "FILL"

      base, quote = fill["product_id"].split("-", 2)
      { fill_id: fill["entry_id"], order_id: fill["order_id"], symbol: fill["product_id"], base: base, quote: quote,
        side: fill["side"].downcase, price: exact(fill["price"]), quantity: coinbase_quantity(fill),
        fee: exact(fill["commission"]), executed_at: Time.iso8601(fill["trade_time"]), message: fill }
    end

    # A trade from Kraken's TradesHistory, keyed by its txid. `names` maps Kraken's pair names to the two
    # coins (Account::Kraken#coins). A margin trade is a position, not coins held, so it is left out.
    def from_kraken(txid, trade, names)
      return unless exact(trade["margin"]).zero?

      base, quote = names.fetch(trade["pair"]) { raise Account::Error, "kraken: no pair #{trade["pair"]}" }
      { fill_id: txid, order_id: trade["ordertxid"], symbol: trade["pair"], base: base, quote: quote,
        side: trade["type"], message: trade.merge("txid" => txid), **kraken_figures(trade) }
    end

    private

    # A fill sized in the quote (size_in_quote) is converted to the base at its price: that quantity is
    # ours, worked out to 18 places.
    def coinbase_quantity(fill)
      size = exact(fill["size"])
      fill["size_in_quote"] ? size.div(exact(fill["price"]), 40).round(18) : size
    end

    # Kraken's amounts are text; its time is a JSON number of seconds, read exactly.
    def kraken_figures(trade)
      { price: exact(trade["price"]), quantity: exact(trade["vol"]), fee: exact(trade["fee"]),
        executed_at: Time.at(exact(trade["time"]).to_r).utc }
    end

    # The exchange's number, as text or JSON number, as an exact decimal.
    def exact(value) = BigDecimal(value.to_s)
  end
end
