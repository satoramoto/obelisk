# Chunk loader for Backtest::Replay: reads quotes, trades, and prediction resolutions in bounded slices.
module Backtest::Replay::Loader
  private

  def load_chunk(range, shift)
    events = load_quotes(range) + load_trades(range) + load_resolutions(range)
    events = events.map { |event| event.with(at: event.at + shift) } unless shift.zero?
    events.sort_by! { |event| [ event.at, event.priority, event.sort_id ] }
  end

  def load_quotes(range)
    Quote.where(market_id: @market_ids, sampled_at: range)
         .pluck(:sampled_at, :market_id, :bid, :bid_size, :ask, :ask_size)
         .map { |row| Backtest::Replay::QuoteEvent.new(row[0], row[1], dec(row[2]), dec(row[3]), dec(row[4]), dec(row[5])) }
  end

  def load_trades(range)
    Trade.where(market_id: @market_ids, traded_at: range)
         .pluck(:traded_at, :market_id, :id, :trade_id, :side, :price, :size)
         .map { |row| Backtest::Replay::TradeEvent.new(row[0], row[1], row[2], row[3], row[4], dec(row[5]), dec(row[6])) }
  end

  def load_resolutions(range)
    return [] unless ActiveRecord::Base.connection.table_exists?(:prediction_contracts)

    ActiveRecord::Base.connection.select_all(resolution_sql(range)).map { |row| build_resolution(row) }
  end

  def resolution_sql(range)
    op = range.exclude_end? ? "<" : "<="
    sql = "SELECT resolved_at, market_id, settlement_price, outcome, event_id FROM prediction_contracts " \
          "WHERE market_id IN (?) AND resolved_at >= ? AND resolved_at #{op} ? AND settlement_price IS NOT NULL"
    ActiveRecord::Base.sanitize_sql_array([ sql, @market_ids, range.begin, range.end ])
  end

  def build_resolution(row)
    at = ActiveModel::Type::DateTime.new.cast(row["resolved_at"])
    Backtest::Replay::ResolutionEvent.new(
      at, row["market_id"].to_i, dec(row["settlement_price"]), row["outcome"], row["event_id"]
    )
  end

  def dec(value) = value.nil? ? nil : BigDecimal(value.to_s)
end
