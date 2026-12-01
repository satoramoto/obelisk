# Price history: a bar a market an interval, built from the exchange's own trades. `interval` is in
# seconds (60 today). bid_close and ask_close are the ticker's top of book when the bar was last
# written, so a minute with no trades still says where the market stood in the next one.
class CreateCandles < ActiveRecord::Migration[8.1]
  def change
    create_table :candles do |t|
      t.references :market, null: false, foreign_key: true, index: false
      t.integer :interval, null: false
      t.datetime :opened_at, null: false
      t.float :open, null: false
      t.float :high, null: false
      t.float :low, null: false
      t.float :close, null: false
      t.float :volume, null: false, default: 0
      t.integer :trades, null: false, default: 0
      t.float :bid_close
      t.float :ask_close
      t.timestamps
    end
    add_index :candles, %i[market_id interval opened_at], unique: true
    add_index :candles, %i[interval opened_at]
  end
end
