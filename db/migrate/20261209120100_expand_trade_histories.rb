class ExpandTradeHistories < ActiveRecord::Migration[8.1]
  def change
    change_table :trade_histories, bulk: true do |t|
      t.string :direction, null: false, default: "backward"
      t.string :cursor
      t.string :newest_cursor
      t.datetime :newest_traded_at
      t.boolean :source_exhausted, null: false, default: false
      t.bigint :candles_added, null: false, default: 0
    end
  end
end
