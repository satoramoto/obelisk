require "test_helper"

class PairMovement::ChainTest < ActiveSupport::TestCase
  test "known state sequence has exact transition counts and normalized rows" do
    chain = chain([ -20, -20, 0, 20, 20, 0, -20 ])

    assert_equal([ [ 1, 1, 0 ], [ 1, 0, 1 ], [ 0, 1, 1 ] ], chain.rows.map { |row| row[:cells].pluck(:count) })
    assert_equal 6, chain.transitions
    assert_equal "underperforming", chain.latest_state
    chain.rows.each { |row| assert_in_delta(1, row[:cells].sum { |cell| cell[:probability] }) }
  end

  test "tracking includes both boundaries and gaps never create transitions" do
    chain = chain([ -10, 10, nil, 20, -20 ])

    assert_equal 4, chain.samples
    assert_equal 2, chain.transitions
    assert_equal 1, chain.rows[1][:cells][1][:count]
    assert_nil chain.timeline[2][:state]
    assert_in_delta 0.8, chain.coverage
  end

  test "unobserved rows stay null while an observed impossible transition is zero" do
    chain = chain([ 0, 0 ])

    assert_nil chain.rows[0][:cells][0][:probability]
    assert_equal 0, chain.rows[1][:cells][0][:probability]
    assert_equal 1, chain.rows[1][:cells][1][:probability]
  end

  test "the empty chain reports no invented current state or probability" do
    chain = chain([ nil, nil ])

    assert_nil chain.latest_at
    assert_nil chain.latest_state
    assert_predicate chain, :stale
    assert_equal 0, chain.samples
    assert_equal 0, chain.transitions
    assert_equal 0, chain.coverage
  end

  private

  def chain(values)
    to = Time.utc(2026, 12, 6, 12)
    from = to - values.size.minutes
    returns = values.each_with_index.filter_map { |value, i| [ from + (i + 1).minutes, value ] if value }.to_h
    PairMovement::Chain.new(returns, interval: 60, threshold: 10, window: from...to)
  end
end
