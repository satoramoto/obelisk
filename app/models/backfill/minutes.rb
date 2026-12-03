# One market's trades as minute candles, from trades that arrive in any order (Backfill reads some
# exchanges newest first): open is the earliest trade's price, close the latest's.
class Backfill::Minutes
  def initialize
    @minutes = {}
  end

  def add(prints) = prints.each { |print| (@minutes[Bar.opening(print.at, 60)] ||= Minute.new(print)) << print }

  # Candle rows for each whole minute of `span` read: not the one its start falls in, of which only
  # part was read, nor those from its end's on, which the feeds are writing.
  def bars(span)
    first = Bar.opening(span.begin, 60) + 60
    last = Bar.opening(span.end, 60)
    @minutes.filter_map { |opened_at, minute| minute.row(opened_at) if opened_at >= first && opened_at < last }
  end

  # One minute's candle as its trades arrive.
  class Minute
    def initialize(print)
      @first_at = @last_at = print.at
      @open = @close = @high = @low = print.price
      @volume = 0.0
      @trades = 0
    end

    def <<(print)
      reach(print)
      @high = [ @high, print.price ].max
      @low = [ @low, print.price ].min
      @volume += print.size
      @trades += 1
    end

    # An earlier trade opens the minute, a later one closes it.
    def reach(print)
      opening(print) if print.at < @first_at
      closing(print) if print.at > @last_at
    end

    def opening(print)
      @first_at = print.at
      @open = print.price
    end

    def closing(print)
      @last_at = print.at
      @close = print.price
    end

    def row(opened_at)
      { opened_at: opened_at, open: @open, high: @high, low: @low, close: @close, volume: @volume, trades: @trades }
    end
  end
end
