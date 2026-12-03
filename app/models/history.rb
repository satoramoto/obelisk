# Walks an exchange's public REST trade history a page at a time, for Backfill (docs/backfill.md).
# Each exchange model says how to ask for one page (Exchange::*#history); History::Backward says how
# to move from page to page without losing or repeating a trade.
module History
  TRIES = 4

  module_function

  # Pages of Prints over `span` (a Range of Times), newest page first; see History::Backward.
  def backward(span, page:, step:, skipped: [ 0 ], &fetch)
    Backward.new(span, page: page, step: step, skipped: skipped).pages(&fetch)
  end

  # The block's answer, tried again after 2, 4 and 8 seconds when it raises: an exchange that turns a
  # request away for its rate limit usually takes the next one. Under a reactor the wait yields.
  def attempt(tries: TRIES, wait: ->(seconds) { sleep seconds })
    tried = 0
    begin
      tried += 1
      yield
    rescue StandardError
      raise if tried >= tries

      wait.call(2**tried)
      retry
    end
  end
end
