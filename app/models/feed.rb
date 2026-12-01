# One exchange's WebSocket feed as the feeds process last saw it (Feed::Stream runs it).
class Feed < ApplicationRecord
  validates :exchange, presence: true, inclusion: { in: Exchange::NAMES }

  scope :ordered, -> { order(:exchange) }

  # What a drain's news does to a row: the state is the latest, the times are the latest the news has,
  # and the counts add up.
  ON_DUPLICATE = <<~SQL.squish.freeze
    state = excluded.state,
    connected_at = COALESCE(excluded.connected_at, feeds.connected_at),
    last_message_at = COALESCE(excluded.last_message_at, feeds.last_message_at),
    messages = feeds.messages + excluded.messages,
    reconnects = feeds.reconnects + excluded.reconnects,
    gaps = feeds.gaps + excluded.gaps,
    last_error = COALESCE(excluded.last_error, feeds.last_error),
    failed_at = COALESCE(excluded.failed_at, feeds.failed_at),
    updated_at = excluded.updated_at
  SQL

  # Saves what each feed did since the last drain (Tape::FeedNews by exchange), one statement. A feed
  # that only heard messages since the last drain is connected.
  def self.record!(news, now: Time.current)
    rows = news.map do |exchange, feed|
      feed.to_h.merge(exchange: exchange, state: feed.state || "connected", created_at: now, updated_at: now)
    end
    upsert_all(rows, unique_by: :exchange, on_duplicate: Arel.sql(ON_DUPLICATE)) if rows.any?
  end

  # Seconds since the feed last heard anything; nil if it never has.
  def age(now = Time.current) = last_message_at && (now - last_message_at).round(3)
end
