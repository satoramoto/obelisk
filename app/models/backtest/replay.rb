# Chronological event stream of quotes, trades, and prediction resolutions in bounded time chunks.
# Orders simultaneous events by (at, priority, sort_id): quotes (0) precede trades (1), then resolutions (2).
class Backtest::Replay
  include Enumerable
  include Backtest::Replay::Loader

  DEFAULT_CHUNK_SECONDS = 3600

  QuoteEvent = Data.define(:at, :market_id, :bid, :bid_size, :ask, :ask_size) do
    def kind = :quote
    def priority = 0
    def sort_id = market_id
  end

  TradeEvent = Data.define(:at, :market_id, :id, :trade_id, :side, :price, :size) do
    def kind = :trade
    def priority = 1
    def sort_id = id
  end

  ResolutionEvent = Data.define(:at, :market_id, :settlement_price, :outcome, :event_id) do
    def kind = :resolution
    def priority = 2
    def sort_id = market_id
  end

  def initialize(market_ids:, from_at:, to_at:, options: {})
    @market_ids = Array(market_ids).map(&:to_i).uniq
    @from_at = from_at
    @to_at = to_at
    @options = options.to_h.transform_keys(&:to_sym)
    @chunk_seconds = (@options[:chunk_seconds] || DEFAULT_CHUNK_SECONDS).to_f
  end

  def each(&block)
    return enum_for(:each) unless block_given?
    return if @market_ids.empty? || @to_at <= @from_at

    schedule.each { |segment| stream_segment(segment, &block) }
  end

  private

  def schedule
    return block_shuffle_schedule if @options[:block_shuffle]
    return time_shift_schedule if @options[:time_shift].to_f != 0.0

    [ [ @from_at, @to_at, 0.0, true ] ]
  end

  def time_shift_schedule
    span = @to_at - @from_at
    shift = @options[:time_shift].to_f % span
    return [ [ @from_at, @to_at, 0.0, true ] ] if shift.zero?

    split = @to_at - shift
    [ [ split, @to_at, -(split - @from_at), true ], [ @from_at, split, shift, false ] ]
  end

  def block_shuffle_schedule
    blocks = partition_blocks(block_size_seconds)
    shuffled = blocks.shuffle(random: Random.new((@options[:seed] || 42).to_i))
    shuffled.each_with_index.map do |(src_from, src_to, inclusive), idx|
      [ src_from, src_to, blocks[idx][0] - src_from, inclusive ]
    end
  end

  def block_size_seconds
    raw = @options[:block_shuffle]
    return raw.to_f if raw.is_a?(Numeric) && raw.positive?

    [ (@to_at - @from_at) / 10.0, 60.0 ].max
  end

  def partition_blocks(size)
    blocks = []
    cursor = @from_at
    while cursor < @to_at
      stop = [ cursor + size, @to_at ].min
      blocks << [ cursor, stop, stop >= @to_at ]
      cursor = stop
    end
    blocks
  end

  def stream_segment(segment, &block)
    seg_from, seg_to, shift, inclusive = segment
    cursor = seg_from
    while cursor < seg_to
      stop = [ cursor + @chunk_seconds, seg_to ].min
      range = inclusive && stop >= seg_to ? (cursor..stop) : (cursor...stop)
      load_chunk(range, shift).each(&block)
      cursor = stop
    end
  end
end
