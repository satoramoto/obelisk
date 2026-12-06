# An empirical first-order chain of the pair's relative return. Adjacent states only; a missing
# return breaks the chain. Counts, not averaged probabilities, can later be combined in rollups.
class PairMovement::Chain
  STATES = %w[underperforming tracking outperforming].freeze

  attr_reader :interval, :threshold, :window

  def initialize(returns, interval:, threshold:, window:)
    @returns = returns
    @interval = interval
    @threshold = threshold
    @window = window
  end

  def samples = @returns.size
  def expected_samples = ((window.end - window.begin) / interval).to_i
  def coverage = samples.fdiv(expected_samples)
  def latest_at = @returns.keys.last
  def latest_return_bps = @returns.values.last
  def latest_state = states.last&.last
  def stale = latest_at != window.end
  def transitions = counts.sum(&:sum)
  def from = window.begin
  def to = window.end

  def rows
    STATES.each_with_index.map do |name, i|
      total = counts[i].sum
      { state: name, count: total, cells: cells(counts[i], total) }
    end
  end

  # A bounded, regularly spaced strip: nil is an observed gap, never a zero return.
  def timeline
    recent_start.step(window.end.to_i, interval).map { |at| slot(Time.at(at).utc) }
  end

  def history = @returns.keys.map { |at| slot(at) }

  private

  def recent_start = [ window.begin + interval, window.end - 119 * interval ].max.to_i

  def slot(time)
    value = @returns[time]
    { at: time, return_bps: value, state: value.nil? ? nil : state(value) }
  end

  def state(value)
    return STATES[0] if value < -threshold
    return STATES[2] if value > threshold

    STATES[1]
  end

  def states = @states ||= @returns.map { |at, value| [ at, state(value) ] }

  def counts
    @counts ||= Array.new(3) { Array.new(3, 0) }.tap do |matrix|
      states.each_cons(2) do |before, after|
        matrix[STATES.index(before[1])][STATES.index(after[1])] += 1 if after[0] - before[0] == interval
      end
    end
  end

  def cells(counts, total)
    STATES.each_with_index.map do |name, i|
      { state: name, count: counts[i], probability: total.positive? ? counts[i].fdiv(total) : nil }
    end
  end
end
