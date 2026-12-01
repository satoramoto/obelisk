# The top levels of each market's order book as the feeds process last kept it in memory: one row a
# market, replaced about once a second. Each side is a JSON list of [price, size], best first.
class CreateBookSnapshots < ActiveRecord::Migration[8.1]
  def change
    create_table :book_snapshots do |t|
      t.references :market, null: false, foreign_key: true, index: { unique: true }
      t.json :bids, null: false, default: []
      t.json :asks, null: false, default: []
      t.datetime :observed_at, null: false, precision: 6
      t.timestamps
    end
  end
end
