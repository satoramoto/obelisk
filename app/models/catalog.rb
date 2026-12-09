require "net/http"

# Each exchange's own list of the markets it trades (Exchange::*#catalog), saved as Listings: what the
# pair browser offers (docs/feeds.md, "Catalogs"). The feeds process reads them when it starts and every
# EVERY seconds, in a fiber (Feeds); `bin/rails catalog:refresh` reads them now. Reading a catalog
# subscribes to nothing.
class Catalog
  EVERY = 6 * 60 * 60
  TIMEOUT = 20

  class Error < StandardError; end

  # A public, keyless GET's body; anything but a 2xx raises. Under the feeds' reactor its socket
  # yields the fiber while it waits.
  def self.get(url)
    uri = URI(url)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: TIMEOUT,
                                                   read_timeout: TIMEOUT) do |http|
      http.get(uri.request_uri, "Accept" => "application/json", "User-Agent" => "obelisk")
    end
    raise Error, "#{uri.host} answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    response.body
  end

  def initialize(get: self.class.method(:get), connect: WebSocketConnection.method(:connect))
    @get = get
    @connect = connect
  end

  # One exchange's listings, read from its catalog: [{ symbol:, base:, quote:, name: }].
  def read(exchange) = exchange.catalog(get: @get, connect: @connect)

  # Reads and saves every exchange's catalog now, outside the feeds: { exchange => listings saved, or
  # the error that stopped it }. One exchange failing leaves the others' saved.
  def refresh!(exchanges = Exchange::NAMES.map { |name| Exchange.named(name, []) })
    exchanges.to_h do |exchange|
      listings = read(exchange)
      saved = Listing.record!(exchange.name, listings)
      PredictionContract.record!(exchange.name, listings) if listings.any? { |row| row[:contract] }
      [ exchange.name, saved ]
    rescue StandardError => e
      [ exchange.name, "#{e.class}: #{e.message}" ]
    end
  end
end
