# Each market's top of book once a second, as its exchange's ticker last said it: what cross-venue
# spreads are worked out from (docs/timescale.md). On SQLite only the last minutes are kept
# (Quote::KEEP); on PostgreSQL it is a hypertable, compressed after five minutes.
class CreateQuotes < ActiveRecord::Migration[8.1]
  def change
    create_table :quotes, id: false do |t|
      t.references :market, null: false, foreign_key: true, index: false
      t.datetime :sampled_at, null: false
      t.datetime :observed_at, null: false
      t.float :bid, null: false
      t.float :bid_size
      t.float :ask, null: false
      t.float :ask_size
    end
    add_index :quotes, %i[market_id sampled_at], unique: true
    add_index :quotes, :sampled_at
  end
end
