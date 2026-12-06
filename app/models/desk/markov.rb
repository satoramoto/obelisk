# Presentation choices for the Markov layout. Cache the bounded result for at most 30 seconds so
# tick-by-tick Desk morphs do not refit history. A backfill is visible on the next refresh.
class Desk::Markov
  VENUES = { "CB" => "coinbase", "KR" => "kraken", "CDC" => "cryptocom", "GT" => "gate" }.freeze
  WINDOWS = { "24H" => 24, "7D" => 168, "30D" => 720 }.freeze
  BANDS = { "0bp" => 0, "5bp" => 5, "10bp" => 10, "25bp" => 25, "50bp" => 50 }.freeze
  QUOTES = %w[USD USDT USDC EUR BTC ETH].freeze

  def initialize(state, now: Time.current)
    @state = state
    @now = now
  end

  def props
    key = [ "markov-v1", choices, @state.markov_selection, Watch.version, @now.to_i / 30 ]
    Rails.cache.fetch(key, expires_in: 30.seconds) { calculate }
  end

  private

  def choices
    @choices ||= {
      venue: @state.tab("markov-venue", VENUES.keys),
      quote: @state.tab("markov-quote", QUOTES, "USD"),
      interval: @state.tab("markov-interval", PairMovement::INTERVALS.keys, "5m"),
      window: @state.tab("markov-window", WINDOWS.keys, "7D"),
      band: @state.tab("markov-band", BANDS.keys, "10bp")
    }
  end

  def analysis
    @analysis ||= PairMovement.new({ exchange: VENUES.fetch(choices[:venue]), quote: choices[:quote],
                                     interval: choices[:interval], hours: WINDOWS.fetch(choices[:window]),
                                     threshold_bps: BANDS.fetch(choices[:band]) }, now: @now)
  end

  def calculate
    symbols = analysis.symbols
    benchmark = @state.tab("markov-benchmark", symbols, default_benchmark(symbols))
    asset = @state.tab("markov-asset", symbols - [ benchmark ])
    choices.merge(symbols: symbols, matrix: analysis.matrix, asset: asset, benchmark: benchmark,
                  **boundaries, chain: summary(asset, benchmark))
  end

  def boundaries = { from: analysis.from.iso8601, to: analysis.to.iso8601 }

  def default_benchmark(symbols) = symbols.include?("BTC-USD") ? "BTC-USD" : symbols.first

  def summary(asset, benchmark)
    return unless asset && benchmark

    chain = analysis.chain(asset: asset, benchmark: benchmark)
    %i[samples expected_samples coverage transitions latest_return_bps latest_state stale rows].index_with do |name|
      chain.public_send(name)
    end.merge(latest_at: chain.latest_at&.iso8601,
              timeline: chain.timeline.map { |point| point.merge(at: point[:at].iso8601) })
  end
end
