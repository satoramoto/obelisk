# Coinbase app buys and sells, from /v2/accounts/:id/transactions. Keep the signed amounts and
# status exactly as reported; native_amount is not an execution price or a fee (docs/cost-basis.md).
class AccountTransaction < ApplicationRecord
  attribute :amount, ExactDecimal.new
  attribute :native_amount, ExactDecimal.new

  validates :account_id, :transaction_id, :status, :currency, :native_currency, :executed_at, presence: true
  validates :kind, inclusion: { in: %w[buy sell] }
  validates :amount, :native_amount, numericality: true

  def self.read(account_id, transaction)
    return unless %w[buy sell].include?(transaction["type"])

    { account_id: account_id, transaction_id: transaction.fetch("id"), kind: transaction.fetch("type"),
      status: transaction.fetch("status"), currency: transaction.fetch("amount").fetch("currency"),
      amount: transaction.fetch("amount").fetch("amount"),
      native_currency: transaction.fetch("native_amount").fetch("currency"),
      native_amount: transaction.fetch("native_amount").fetch("amount"),
      executed_at: Time.iso8601(transaction.fetch("created_at")), message: transaction }
  end

  # Explicit updated_at avoids Rails comparing JSON values, which PostgreSQL json does not support.
  def self.refresh!(rows)
    upsert_all(rows.map { |row| row.merge(updated_at: Time.current) }, unique_by: :transaction_id)
  end

  # A pending purchase can complete later. Re-reading updates the source record without duplicating it.
  # The return value counts new transactions only, not those whose status was refreshed.
  def self.record!(rows)
    return 0 if rows.empty?

    rows.each { |row| new(row).validate! }
    transaction do
      added = insert_all(rows, unique_by: :transaction_id, returning: %i[id]).length
      refresh!(rows)
      added
    end
  end
end
