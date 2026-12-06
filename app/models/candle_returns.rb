# One log return per market and closed UTC interval, derived from saved minute closes. Longer
# intervals use their exact boundary closes; no carry-forward and no averaging across exchanges.
class CandleReturns
  def initialize(markets, window:, interval:)
    @markets = markets
    @window = window
    @interval = interval
  end

  def by_market
    candles.group_by(&:first).transform_values do |rows|
      rows.each_cons(2).filter_map { |before, after| sample(before, after) }.to_h
    end
  end

  private

  def candles
    Candle.minutes.of(@markets).between(@window.begin - 60, @window.end).at_closes(@interval)
          .chronological.pluck(:market_id, :opened_at, :close)
  end

  def sample(before, after)
    return unless after[1] - before[1] == @interval
    return unless [ before[2], after[2] ].all? { |price| price&.finite? && price.positive? }

    [ after[1] + 60, Math.log(after[2]) - Math.log(before[2]) ]
  end
end
