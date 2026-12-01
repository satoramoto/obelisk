# Saves what the Tape hands on, from a thread of its own, so the feeds process's reactor never waits
# on SQLite (opal found SQLite's write lock on the hot path cost more than the network:
# openspec/changes/vast-feeds-off-active-job there). Batches queue in memory; each is one transaction.
class Tape::Writer
  def initialize(ids: Market.ids_by_key)
    @ids = ids
    @queue = Thread::Queue.new
    @written = 0
  end

  attr_reader :written

  def start
    @thread = Thread.new do
      while (batch = @queue.pop)
        write(batch)
      end
    end
    self
  end

  def <<(batch)
    @queue << batch unless batch.empty?
    self
  end

  # Writes what is queued, then ends the thread.
  def stop
    @queue.close
    @thread&.join
  end

  def write(batch, now: Time.current)
    ActiveRecord::Base.connection_pool.with_connection do
      ActiveRecord::Base.transaction { save(batch, now) }
    end
    @written += 1
  rescue StandardError => e
    Rails.logger.error("Tape writer: #{e.class}: #{e.message}")
  end

  private

  def save(batch, now)
    Ticker.record!(batch.ticks, ids: @ids, now: now)
    BookSnapshot.record!(batch.books, ids: @ids, now: now)
    Candle.record!(batch.bars, ids: @ids, now: now)
    Trade.record!(batch.prints, ids: @ids, now: now)
    Trade.prune!(now)
    Feed.record!(batch.feeds, now: now)
  end
end
