# One row a market we watch: an exchange's own symbol and the pair it trades, in our names
# (docs/feeds.md). Commodities and other assets the analytics will read later are markets too, with
# their own asset_class and source, so price history has one shape whatever it is the price of.
class CreateMarkets < ActiveRecord::Migration[8.1]
  def change
    create_table :markets do |t|
      t.string :exchange, null: false
      t.string :symbol, null: false
      t.string :base, null: false
      t.string :quote, null: false
      t.string :asset_class, null: false, default: "crypto"
      t.timestamps
    end
    add_index :markets, %i[exchange symbol], unique: true
    add_index :markets, %i[base quote]
  end
end
