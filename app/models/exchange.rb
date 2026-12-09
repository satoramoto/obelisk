# The exchanges whose public market data Obelisk reads, each a model of its own WebSocket feed: where
# it is, what to subscribe to, how to answer it, and how to read its messages into Ticks, Prints and
# BookChanges (docs/feeds.md names the field each figure comes from).
#
# An instance may keep what the current connection has seen, such as sequence numbers, and raises
# Exchange::Gap when one is missed, so the feed reconnects and starts from a fresh snapshot; `reset!`
# forgets it when a connection opens.
module Exchange
  class Gap < StandardError; end

  CRYPTO_NAMES = %w[coinbase kraken cryptocom gate].freeze
  PREDICTION_NAMES = %w[kalshi polymarket].freeze
  NAMES = (CRYPTO_NAMES + PREDICTION_NAMES).freeze

  module_function

  def named(name, symbols)
    klass = { "coinbase" => Coinbase, "kraken" => Kraken, "cryptocom" => CryptoCom, "gate" => Gate,
              "kalshi" => Kalshi, "polymarket" => Polymarket }.fetch(name.to_s)
    klass.new(symbols)
  end

  # A number the exchange sent as a string or a number, as a Float; nil stays nil.
  def number(value) = value.nil? || value == "" ? nil : Float(value)

  # The exchange's time: an ISO 8601 string, or milliseconds since the epoch.
  def time(value)
    case value
    when Integer then Time.at(value / 1000, value % 1000, :millisecond).utc
    when String then Time.iso8601(value).utc
    end
  end
end
