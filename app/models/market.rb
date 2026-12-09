# A market we watch: one exchange's symbol, and the pair it trades in our names (base and quote, as
# "BTC" and "USD"). Markets on different exchanges that trade the same pair are one Pair.
class Market < ApplicationRecord
  has_one :ticker, dependent: :destroy
  has_one :book_snapshot, dependent: :destroy
  has_one :prediction_contract, dependent: :nullify
  has_many :candles, dependent: :delete_all
  has_many :trades, dependent: :delete_all
  has_many :quotes, dependent: :delete_all

  validates :exchange, :symbol, :base, :quote, presence: true

  scope :watched, -> { joins("INNER JOIN watches ON watches.base = markets.base AND watches.quote = markets.quote") }

  scope :quoted_in, ->(quote) { where(quote: quote) }

  scope :on, ->(exchange) { where(exchange: exchange) }
  scope :trading, ->(base, quote) { where(base: base.upcase, quote: quote.upcase) }
  scope :with_ticker, -> { eager_load(:ticker) }
  scope :with_book, -> { eager_load(:book_snapshot) }
  scope :ordered, -> { order(:base, :quote, :exchange) }

  # The markets config/markets.yml names, by exchange: { "coinbase" => ["BTC-USD", ...] }.
  def self.configured(path = Rails.root.join("config/markets.yml"))
    YAML.safe_load_file(path).slice(*Exchange::NAMES)
  end

  # Makes sure a row exists for each market `exchanges` watch, each with the pair its exchange reads
  # from the symbol. One statement, whatever is already there.
  def self.watch!(exchanges)
    now = Time.current
    rows = exchanges.flat_map do |exchange|
      exchange.symbols.map do |symbol|
        base, quote = exchange.pair(symbol)
        asset_class = exchange.respond_to?(:asset_class) ? exchange.asset_class : "crypto"
        { exchange: exchange.name, symbol: symbol, base: base, quote: quote, asset_class: asset_class,
          created_at: now, updated_at: now }
      end
    end
    upsert_all(rows, unique_by: %i[exchange symbol], update_only: %i[base quote asset_class]) if rows.any?
  end

  # { [exchange, symbol] => id } for every market, as the Tape keys them.
  def self.ids_by_key = pluck(:exchange, :symbol, :id).to_h { |exchange, symbol, id| [ [ exchange, symbol ], id ] }

  def key = [ exchange, symbol ]
  def pair = Pair.new(base, quote)
end
