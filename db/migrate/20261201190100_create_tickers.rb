# Each market's ticker: its latest top of book and last trade price, as its exchange last said them.
# One row a market, replaced in place; the history is in candles.
class CreateTickers < ActiveRecord::Migration[8.1]
  def change
    create_table :tickers do |t|
      t.references :market, null: false, foreign_key: true, index: { unique: true }
      t.float :bid
      t.float :bid_size
      t.float :ask
      t.float :ask_size
      t.float :last
      t.float :volume_24h
      t.datetime :observed_at, null: false, precision: 6
      t.timestamps
    end
  end
end
