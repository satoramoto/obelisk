# The top levels of a market's order book as the feeds process last kept it. Each side is a list of
# [price, size], best first.
class BookSnapshot < ApplicationRecord
  belongs_to :market

  # Saves the books Tape#drain handed on, one statement: `books` is [[key, OrderBook], ...].
  def self.record!(books, ids:, levels: Tape::BOOK_LEVELS, now: Time.current)
    rows = books.filter_map do |key, book|
      next unless (market_id = ids[key])

      { market_id: market_id, bids: book.bids(levels), asks: book.asks(levels), observed_at: book.at || now,
        created_at: now, updated_at: now }
    end
    upsert_all(rows, unique_by: :market_id, update_only: %i[bids asks observed_at]) if rows.any?
  end
end
