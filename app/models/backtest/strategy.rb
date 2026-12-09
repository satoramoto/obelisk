# Base interface for point-in-time backtesting strategies (docs/backtesting.md).
class Backtest::Strategy
  attr_reader :params

  def initialize(params = {})
    @params = params.to_h.transform_keys(&:to_sym)
  end

  def on_start(_context) = nil
  def on_quote(_quote, _context) = nil
  def on_trade(_trade, _context) = nil
  def on_resolution(_resolution, _context) = nil
  def on_finish(_context) = nil
end
