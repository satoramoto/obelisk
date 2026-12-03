# Pages of Prints from a span's end back to its start, for an exchange that answers "the newest
# `page` trades up to a time", where the time is only as fine as `step` seconds. The block is given
# the time a page must reach back from and returns that page's Prints, which repeat trades from the
# same step as the page before: those are left out, by trade id. When a full page holds nothing new,
# more than a page of trades share one step: the cursor moves back a step, and the step is counted in
# `skipped`, as trades in it may not have been read.
class History::Backward
  def initialize(span, page:, step:, skipped:)
    @span = span
    @page = page
    @step = step
    @skipped = skipped
    @before = span.end
    @seen = {}
  end

  def pages(&fetch)
    Enumerator.new do |pages|
      while @before
        kept = turn(fetch.call(@before))
        pages << kept if kept.any?
      end
    end
  end

  private

  # What to hand on from one page; moves the cursor, to nil when the history is done.
  def turn(prints)
    fresh = unseen(prints)
    return crowded(prints.size) if fresh.empty?

    oldest = fresh.min_by(&:at).at
    @before = (oldest if oldest >= @span.begin && prints.size == @page)
    remember(fresh, oldest)
    fresh.select { |print| @span.cover?(print.at) }
  end

  def unseen(prints) = prints.reject { |print| @seen.key?(print.trade_id) || print.at >= @span.end }

  def crowded(size)
    if size < @page
      @before = nil
    else
      @skipped[0] += 1
      @before -= @step
    end
    []
  end

  # The trades the next page may repeat: those within a step of the oldest.
  def remember(fresh, oldest)
    fresh.each { |print| @seen[print.trade_id] = print.at }
    @seen.select! { |_id, at| at < oldest + @step }
  end
end
