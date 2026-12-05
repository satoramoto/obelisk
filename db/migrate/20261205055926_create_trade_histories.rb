# How far back each market's trade history has been read (TradeHistory, docs/history.md): the oldest
# trade id reached, whether that was the market's first, and what it cost the exchange. One row a
# market; bin/history starts from it again after a restart.
class CreateTradeHistories < ActiveRecord::Migration[8.1]
  def change
    create_table :trade_histories do |t|
      t.references :market, null: false, foreign_key: true, index: { unique: true }
      # The exchange's ids, as numbers: Coinbase numbers a product's trades 1, 2, 3, ... in order.
      t.bigint :newest_trade_id
      t.bigint :oldest_trade_id
      t.datetime :oldest_traded_at
      # When the oldest trade there is was reached; nil while there is more to read.
      t.datetime :completed_at
      # Requests sent, and trades read and saved (a trade the feeds already saved is read, not saved).
      t.bigint :pages, null: false, default: 0
      t.bigint :trades_read, null: false, default: 0
      t.bigint :trades_saved, null: false, default: 0
      t.string :last_error
      t.datetime :last_error_at
      t.timestamps
    end
  end
end
