# Satoshi's own fills on each exchange, as the exchange's account API reports them (docs/cost-basis.md),
# for working out cost basis. Every amount is an exact decimal kept as its text: SQLite would turn a
# decimal column into a float, and money is never a float here. Fill reads them back as BigDecimal.
class CreateFills < ActiveRecord::Migration[8.1]
  def change
    create_table :fills do |t|
      t.string :venue, null: false
      t.string :fill_id, null: false
      t.string :order_id
      t.string :symbol, null: false
      t.string :base, null: false
      t.string :quote, null: false
      t.string :side, null: false
      t.string :quantity, null: false
      t.string :price, null: false
      t.string :fee, null: false, default: "0"
      t.string :fee_asset
      t.datetime :executed_at, null: false, index: true
      t.json :message, null: false
      t.timestamps
    end
    add_index :fills, %i[venue fill_id], unique: true
  end
end
