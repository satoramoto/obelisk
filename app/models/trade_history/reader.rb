require "async"

# Reads TradeHistories until exhausted (docs/history.md): an exchange's markets one after another in
# the order given, each exchange in a fiber of its own in one reactor, a page at a time, paced to the
# exchange: requests start Exchange::*#trades_pause apart. A page that fails after its tries is
# counted and waited out (TradeHistory::RETRY), and the market goes on. Stops between pages once
# `running` says so.
class TradeHistory::Reader
  def initialize(get:, **options)
    @get = get
    @pause = options.fetch(:pause) { ->(seconds) { sleep seconds } }
    @running = options.fetch(:running) { -> { true } }
    @log = options.fetch(:log) { ->(_line) {} }
    @refresh = options.fetch(:refresh) { Timescale.enabled? }
  end

  def read(histories)
    histories.each { |history| readable!(history.exchange) }
    Sync do |task|
      histories.group_by { |history| history.market.exchange }.map do |_name, list|
        task.async { list.each { |history| read_all(history) } }
      end.each(&:wait)
    end
  end

  private

  def readable!(exchange)
    raise ArgumentError, "#{exchange.name} has no trade history reader yet" unless exchange.respond_to?(:trades_page)
  end

  def read_all(history)
    exchange = history.exchange
    read_one(history, exchange) while !history.complete? && @running.call
  end

  # One page, then what is left of the exchange's pace: requests start at most `trades_pause` apart, so
  # the time a request and its saving take is not added to it.
  def read_one(history, exchange)
    started = now
    history.read_page!(exchange, get: @get)
    progress(history)
    left = exchange.trades_pause - (now - started)
    @pause.call(left) if left.positive?
  rescue StandardError => e
    history.failed!(e)
    @log.call(history.to_s)
    @pause.call(TradeHistory::RETRY)
  end

  def progress(history)
    return unless history.complete? || (history.pages % TradeHistory::LOG_EVERY).zero?

    @log.call(history.to_s)
    Timescale.refresh_bars!(history.oldest_traded_at) if @refresh && history.oldest_traded_at
  end

  def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
end
