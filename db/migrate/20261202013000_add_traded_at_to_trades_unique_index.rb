# A trade is one exchange's trade id at one time. TimescaleDB keeps a hypertable's unique indexes per
# chunk, so each must name the column it is partitioned by (docs/timescale.md); SQLite keeps the same
# index so both stores upsert alike.
class AddTradedAtToTradesUniqueIndex < ActiveRecord::Migration[8.1]
  def change
    remove_index :trades, %i[market_id trade_id], unique: true
    add_index :trades, %i[market_id trade_id traded_at], unique: true
  end
end
