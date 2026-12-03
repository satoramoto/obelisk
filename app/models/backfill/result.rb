# What one market's backfill did (Backfill). `fetched`: trades the exchange sent; `saved`: trades new
# to the table; `known`: trades already saved, of which `same_side` were saved with the side this read
# gave (where the feed's side and the REST side can be compared); `candles`: minutes added;
# `skipped`: instants with more trades than a page holds, where some may not have been read.
class Backfill::Result
  attr_reader :exchange, :symbol, :skipped, :saved, :known, :same_side
  attr_accessor :fetched, :candles, :error

  def initialize(exchange, symbol)
    @exchange = exchange
    @symbol = symbol
    @fetched = @saved = @known = @same_side = @candles = 0
    @skipped = [ 0 ]
    @error = nil
  end

  # Adds what Trade.fill! did with a page.
  def tally(filled)
    @saved += filled.saved
    @known += filled.known
    @same_side += filled.same_side
  end

  def to_s
    line = "#{exchange} #{symbol}: #{fetched} trades read, #{saved} new, #{candles} minutes added"
    line += ", #{known} already saved (#{same_side} with the same side)" if known.positive?
    line += ", #{skipped[0]} crowded instants may be short" if skipped[0].positive?
    error ? "#{line}; stopped: #{error}" : line
  end
end
