# The Arbitrage layout's widgets for one coin (Arbitrage): the edge ladder, the gap log and each book's
# lean, as each widget's props. Every figure is ours, worked out from the books, tickers and quotes the
# feeds saved; the fees are the person's (config/fees.yml).
class Desk::Arbitrage
  SIZES = Arbitrage::Ladder::SIZES
  GAPS = 100
  DAY = 24.hours
  CODES = Parts::VenueTag::CODES

  def initialize(base, fees: Arbitrage::Fees.configured, now: Time.current)
    @base = base
    @fees = fees
    @now = now
    @ladder = Arbitrage::Ladder.new(base, fees: fees, now: now)
  end

  # The size tab's dollars: "$25k" → 25000.
  def self.size(tab) = SIZES.find { |size| Format.dollars(size) == tab } || SIZES.first

  def edge(size)
    { symbol: @base, venues: @ladder.venues.map { |venue| venue_props(venue) },
      routes: SIZES.filter_map { |dollars| @ladder.route(dollars)&.then { |route| route_props(route) } },
      sizes: SIZES, size: size, decimals: decimals }
  end

  def gaps(filter)
    { symbol: @base, gaps: recent.first(GAPS).map { |gap| gap_props(gap) }, hours: hours,
      hour_labels: [ "24h ago", "12h ago", "Now" ], filter: filter }
  end

  def lean(band)
    rows = Arbitrage::Lean.new(@ladder.venues, band: band).rows
    { symbol: @base, band: band, bands: Arbitrage::Lean::BANDS.keys, leads: leads,
      rows: rows.map do |row|
        { venue: CODES.fetch(row.exchange), imbalance: row.imbalance, microprice_bps: row.microprice_bps }
      end }
  end

  private

  def venue_props(venue)
    { venue: CODES.fetch(venue.exchange), quote: venue.quote, bid: venue.bid, ask: venue.ask,
      spread_bps: venue.spread_bps, bid_depth: venue.depth(:bids, Arbitrage::Ladder::DEPTH_BPS),
      ask_depth: venue.depth(:asks, Arbitrage::Ladder::DEPTH_BPS), par: venue.par? }
  end

  def route_props(route)
    { size: route.size, buy: CODES.fetch(route.buy), sell: CODES.fetch(route.sell), gross_bps: route.gross_bps,
      net_bps: route.net_bps }
  end

  # Enough decimals to tell the venues' prices apart: 2 for a coin over $100, 4 under.
  def decimals = @ladder.venues.any? { |venue| venue.mid < 100 } ? 4 : 2

  # The last DAY's dislocations, newest first; one statement.
  def recent = @recent ||= Dislocation.of(@base).since(@now - DAY).newest_first.to_a

  def gap_props(gap)
    { time: gap.opened_at.utc.strftime("%H:%M:%S"), buy: CODES.fetch(gap.buy_exchange),
      sell: CODES.fetch(gap.sell_exchange), peak_bps: gap.peak_bps, net_bps: gap.peak_net_bps(@fees),
      seconds: gap.seconds(@now), size: gap.peak_size, open: gap.open? }
  end

  # How many opened in each of the last 24 hours, oldest first.
  def hours
    counts = Array.new(24, 0)
    recent.each { |gap| counts[23 - ((@now - gap.opened_at) / 1.hour).floor.clamp(0, 23)] += 1 }
    counts
  end

  def leads
    Arbitrage::LeadLag.new(@base, now: @now).leads.map do |lead|
      { leader: CODES.fetch(lead.leader), follower: CODES.fetch(lead.follower), lag_seconds: lead.lag_seconds,
        correlation: lead.correlation }
    end
  end
end
