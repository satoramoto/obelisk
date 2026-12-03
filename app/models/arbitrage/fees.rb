# Each exchange's taker fee in basis points (config/fees.yml), set to the person's own tier. A venue
# left blank has no known fee: a route through it has no net edge.
class Arbitrage::Fees
  def self.configured(path = Rails.root.join("config/fees.yml")) = new(YAML.safe_load_file(path))

  def initialize(bps)
    @bps = bps.to_h.transform_keys(&:to_s)
  end

  # The fee of `exchange`, in basis points; nil when not known.
  def [](exchange) = @bps[exchange.to_s]&.to_f

  # Both legs' fees, in basis points; nil when either is not known.
  def round_trip(buy, sell) = self[buy] && self[sell] && (self[buy] + self[sell])

  def to_h = @bps.dup
end
