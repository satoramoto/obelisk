# Which way each exchange's book for a coin leans (Arbitrage::Venue), and which exchange moves first
# (Arbitrage::LeadLag).
#
# - imbalance: (bid − ask) / (bid + ask) dollars resting within a band of the mid, from −1 (all asks)
#   to 1 (all bids). A book heavy with bids tends to tick up next, briefly.
# - microprice: the mid weighted toward the thinner side, (bid × ask size + ask × bid size) / (bid
#   size + ask size), as basis points from the mid. Above 0 says the next trade is likelier up.
class Arbitrage::Lean
  # The bands imbalance is read within, in basis points of the mid, by the tab that names each.
  BANDS = { "10bp" => 10, "50bp" => 50, "1%" => 100 }.freeze

  Row = Data.define(:exchange, :quote, :imbalance, :microprice_bps, :spread_bps)

  def initialize(venues, band: "50bp")
    @venues = venues
    @band = BANDS.fetch(band)
  end

  def rows = @venues.map { |venue| row(venue) }

  def self.imbalance(bid, ask) = (bid + ask).positive? ? (bid - ask) / (bid + ask) : nil

  def self.microprice_bps(venue)
    bid, bid_size = venue.bids.first
    ask, ask_size = venue.asks.first
    micro = ((bid * ask_size) + (ask * bid_size)) / (bid_size + ask_size)
    Arbitrage.bps(venue.mid, micro)
  end

  private

  def row(venue)
    Row.new(exchange: venue.exchange, quote: venue.quote,
            imbalance: self.class.imbalance(venue.depth(:bids, @band), venue.depth(:asks, @band)),
            microprice_bps: self.class.microprice_bps(venue), spread_bps: venue.spread_bps)
  end
end
