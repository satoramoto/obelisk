# Which exchange's price moves first for a coin, from the last WINDOW of one-second quotes (Quote):
# for each two exchanges, the correlation of their mids' one-second changes with one shifted by 0 to
# LAGS seconds either way. The shift that correlates best says who leads and by how much; a best
# shift of 0 is moving together. A pair with fewer than MIN_SECONDS seconds side by side is left out.
# One statement.
class Arbitrage::LeadLag
  WINDOW = 15.minutes
  LAGS = 5
  MIN_SECONDS = 60

  Lead = Data.define(:leader, :follower, :lag_seconds, :correlation)

  def initialize(base, now: Time.current)
    @base = base.upcase
    @now = now
  end

  # One Lead for each two exchanges with enough seconds side by side, the strongest first.
  def leads
    series = changes
    leads = series.keys.combination(2).filter_map do |first, second|
      lead(first => series[first], second => series[second])
    end
    leads.sort_by { |lead| -lead.correlation }
  end

  # Pearson's correlation of [x, y] pairs; nil when either does not vary.
  def self.pearson(pairs)
    dx, dy = pairs.transpose.map { |values| deviations(values) }
    spread = Math.sqrt(squares(dx) * squares(dy))
    spread.zero? ? nil : dx.zip(dy).sum { |a, b| a * b } / spread
  end

  def self.squares(values) = values.sum { |value| value**2 }

  def self.deviations(values)
    mean = values.sum / values.size
    values.map { |value| value - mean }
  end

  # { second => change from the second before it was quoted }, from { second => log mid }.
  def self.steps(mids) = mids.each_cons(2).to_h { |(_, before), (at, after)| [ at, after - before ] }

  private

  # { exchange => { second => change of log mid } }, one market an exchange (its first dollar quote).
  def changes
    quotes.group_by(&:first).transform_values do |own|
      quote = own.first[1]
      self.class.steps(own.select { |row| row[1] == quote }.to_h { |row| [ row[2].to_i, Math.log(row[3]) ] })
    end
  end

  # [exchange, quote, sampled_at, mid], oldest first.
  def quotes
    Quote.joins(:market).where(markets: { base: @base, quote: Arbitrage::DOLLARS })
         .where(sampled_at: (@now - WINDOW)..@now).order(:sampled_at)
         .pluck("markets.exchange", "markets.quote", :sampled_at, Arel.sql("(quotes.bid + quotes.ask) / 2"))
  end

  # The best shift of the second exchange's changes against the first's: a best lag above 0 pairs the
  # first's change at t with the second's at t + lag, so the second follows.
  def lead(two)
    (first, of_first), (second, of_second) = two.to_a
    lag, r = (-LAGS..LAGS).map do |shift|
      [ shift, correlation(of_first, of_second, shift) ]
    end.select(&:last).max_by(&:last)
    return unless lag

    leader, follower = lag.negative? ? [ second, first ] : [ first, second ]
    Lead.new(leader: leader, follower: follower, lag_seconds: lag.abs, correlation: r)
  end

  def correlation(of_first, of_second, lag)
    pairs = of_first.filter_map { |at, change| [ change, of_second[at + lag] ] if of_second.key?(at + lag) }
    self.class.pearson(pairs) if pairs.size >= MIN_SECONDS
  end
end
