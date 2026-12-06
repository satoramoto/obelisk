# The Relative to BTC panel uses the same model as GraphQL's relativeMovement field.
class Desk::Relative
  PERIODS = { "6H" => 6, "24H" => 24, "72H" => 72, "7D" => 168 }.freeze
  FIGURES = %i[symbol status relative_return_pct asset_return_pct beta correlation coverage].freeze

  def initialize(period, now: Time.current)
    @period = period
    @now = now
  end

  def props
    analysis = RelativeMovement.new(hours: PERIODS.fetch(@period), now: @now)
    { period: @period, periods: PERIODS.keys, rows: analysis.rows.map { |row| figures(row) } }
  end

  private

  def figures(row)
    FIGURES.index_with { |field| row.public_send(field) }.merge(
      observed_from: row.observed_from&.iso8601, observed_to: row.observed_to&.iso8601
    )
  end
end
