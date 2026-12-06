# One bounded backfill, shared between the reader and Desk processes. Queue edits and claims lock
# the same row, so a priority change cannot replace page counters or interrupt an active market.
class BackfillRun < ApplicationRecord
  scope :newest, -> { order(id: :desc) }

  def self.latest = newest.first

  def self.begin!(exchanges, from:, to:)
    markets = exchanges.flat_map do |exchange|
      exchange.symbols.map do |symbol|
        base, quote = exchange.pair(symbol)
        { exchange: exchange.name, symbol: symbol, pair: "#{base}-#{quote}", state: "queued",
          venue: Parts::VenueTag::CODES.fetch(exchange.name) }
      end
    end
    create!(from: from, to: to, markets: markets)
  end

  def claim!(exchange)
    with_lock do
      row = markets.find { |market| market["exchange"] == exchange && market["state"] == "queued" }
      return unless row

      row["state"] = "reading"
      save!
      row["symbol"]
    end
  end

  def record!(result, finished: false)
    with_lock do
      row = markets.find { |market| market.values_at("exchange", "symbol") == [ result.exchange, result.symbol ] }
      row.merge!(result_counts(result))
      row["state"] = result.error ? "stopped" : "complete" if finished
      save!
    end
  end

  def prioritize!(pair: nil, market: nil)
    with_lock do
      queued, other = markets.partition { |row| row["state"] == "queued" }
      first, rest = queued.partition do |row|
        market.present? ? "#{row["venue"]}:#{row["pair"]}" == market : row["pair"] == pair
      end
      raise ActiveRecord::RecordNotFound if first.empty?

      update!(markets: other + first + rest)
    end
  end

  def finish!
    with_lock { update!(state: markets.any? { |row| row["state"] == "stopped" } ? "stopped" : "complete") }
  end

  def stop!
    with_lock do
      markets.each do |row|
        next unless %w[queued reading].include?(row["state"])

        row.merge!("state" => "stopped", "error" => "Backfill interrupted")
      end
      update!(state: "stopped")
    end
  end

  def result_counts(result)
    { "trades" => result.fetched, "minutes" => result.candles, "error" => result.error,
      "saved" => result.saved, "known" => result.known, "skipped" => result.skipped.first }
  end

  def hours = ((to - from) / 3600).round(1)
end
