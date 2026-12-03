# Saves what the Tape hands on, from a thread of its own, so the feeds process's reactor never waits
# on SQLite (opal found SQLite's write lock on the hot path cost more than the network:
# openspec/changes/vast-feeds-off-active-job there). Batches queue in memory; each is one transaction.
class Tape::Writer
  # Work asked of the writer's thread, and the queue its answer comes back on.
  class Errand
    def initialize(work)
      @work = work
      @reply = Thread::Queue.new
    end

    def run
      @reply << ActiveRecord::Base.connection_pool.with_connection { @work.call }
    rescue StandardError => e
      @reply << e
    end

    def answer = @reply.pop.tap { |result| raise result if result.is_a?(StandardError) }
  end

  def initialize(ids: Market.ids_by_key)
    @ids = ids
    @queue = Thread::Queue.new
    @written = 0
  end

  attr_reader :written

  def start
    @thread = Thread.new do
      while (item = @queue.pop)
        item.is_a?(Errand) ? item.run : write(item)
      end
    end
    self
  end

  def <<(batch)
    @queue << batch unless batch.empty?
    self
  end

  # Runs `work` on the writer's thread, after everything queued before it, and returns what it
  # returned (or raises what it raised). A fiber waiting here lets the reactor's others run:
  # Thread::Queue#pop waits through the fiber scheduler. The feeds read the watchlist and save the
  # catalogs this way, so no fiber waits on the database.
  def ask(&work)
    errand = Errand.new(work)
    @queue << errand
    errand.answer
  end

  # Reads each market's id again, after the markets a new watch needs were added (on this thread).
  def reload_ids! = @ids = Market.ids_by_key

  # Writes what is queued, then ends the thread.
  def stop
    @queue.close
    @thread&.join
  end

  def write(batch, now: Time.current)
    ActiveRecord::Base.connection_pool.with_connection do
      ActiveRecord::Base.transaction { save(batch, now) }
      track(now)
    end
    @written += 1
  rescue StandardError => e
    Rails.logger.error("Tape writer: #{e.class}: #{e.message}")
  end

  private

  # Follows the exchanges' books crossing each other (Dislocation), apart from the batch: a failure here
  # is logged and costs no saved message.
  def track(now)
    Dislocation.track!(now: now)
  rescue StandardError => e
    Rails.logger.error("Dislocations: #{e.class}: #{e.message}")
  end

  def save(batch, now)
    Ticker.record!(batch.ticks, ids: @ids, now: now)
    BookSnapshot.record!(batch.books, ids: @ids, now: now)
    Candle.record!(batch.bars, ids: @ids, now: now)
    Trade.record!(batch.prints, ids: @ids, now: now)
    Trade.prune!(now)
    Quote.record!(batch.quotes, sampled_at: batch.at || now, ids: @ids)
    Quote.prune!(now)
    Feed.record!(batch.feeds, now: now)
  end
end
