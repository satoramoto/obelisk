# One fill of one of Satoshi's own orders, as the exchange's account API reported it (docs/cost-basis.md):
# Coinbase's historical fills, Kraken's TradesHistory, Crypto.com's get-trades. `message` keeps the
# exchange's own record; the columns are what CostBasis reads from it. Amounts are exact decimals.
class Fill < ApplicationRecord
  SIDES = %w[buy sell].freeze

  attribute :quantity, ExactDecimal.new
  attribute :price, ExactDecimal.new
  attribute :fee, ExactDecimal.new, default: 0

  validates :venue, inclusion: { in: Exchange::NAMES }
  validates :side, inclusion: { in: SIDES }
  validates :fill_id, :symbol, :base, :quote, :executed_at, presence: true
  validates :quantity, :price, numericality: { greater_than: 0 }
  validates :fee, numericality: { greater_than_or_equal_to: 0 }

  scope :chronological, -> { order(:executed_at, :id) }

  def buy? = side == "buy"

  # The quote currency paid out for a buy, or taken in for a sell, before the fee.
  def notional = quantity * price

  # What a buy cost, fee included, in the quote currency.
  def cost = fee_in?(quote) ? notional + fee : notional

  # What a sell brought in, fee taken off, in the quote currency.
  def proceeds = fee_in?(quote) ? notional - fee : notional

  # The base a buy left in the account, or a sell took out of it: an exchange that takes its fee in the
  # base (Crypto.com may) takes it from what was bought, or on top of what was sold.
  def base_moved
    return quantity unless fee_in?(base)

    buy? ? quantity - fee : quantity + fee
  end

  # A fee in a third asset (CRO, say) is not in the cost or the proceeds; CostBasis says so.
  def fee_counted? = fee.zero? || fee_in?(quote) || fee_in?(base)

  private

  # A fee with no asset named is in the quote currency, as Coinbase's and Kraken's are.
  def fee_in?(asset) = (fee_asset.presence || quote) == asset
end
