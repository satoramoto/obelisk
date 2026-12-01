# The recent trades of each market, one row a trade as the exchange sent it, for the Desk's Recent
# Trades. Only the last minutes are kept (Trade::KEEP); the price history is the candles.
class CreateTrades < ActiveRecord::Migration[8.1]
  def change
    create_table :trades do |t|
      t.references :market, null: false, foreign_key: true, index: false
      t.string :trade_id, null: false
      t.string :side, null: false
      t.float :price, null: false
      t.float :size, null: false
      t.datetime :traded_at, null: false
      t.datetime :created_at, null: false
    end
    add_index :trades, %i[market_id trade_id], unique: true
    add_index :trades, %i[market_id traded_at]
    add_index :trades, :traded_at
  end
end
