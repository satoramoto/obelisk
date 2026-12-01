# A venue's short code (Figma: Venue Tag). v1 venues: CB Coinbase, KR Kraken, CDC Crypto.com.
class Parts::VenueTag < Part
  VENUES = %w[CB KR CDC].freeze
  NAMES = { "CB" => "Coinbase", "KR" => "Kraken", "CDC" => "Crypto.com" }.freeze
  # Our exchange names (Exchange::NAMES) to the venue codes the parts show.
  CODES = { "coinbase" => "CB", "kraken" => "KR", "cryptocom" => "CDC" }.freeze

  props :venue

  def html = el("abbr", { class: "ob-venue-tag ob-num", title: NAMES.fetch(venue) }, venue)
end
