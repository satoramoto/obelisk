# Satoshi's own deposits and withdrawals on each exchange (docs/cost-basis.md), amounts as exact decimal
# text like fills', so lots can follow coins from one exchange to another.
class CreateTransfers < ActiveRecord::Migration[8.1]
  def change
    create_table :transfers do |t|
      t.string :venue, null: false
      t.string :transfer_id, null: false
      t.string :asset, null: false
      t.string :direction, null: false
      t.string :quantity, null: false
      t.string :fee, null: false, default: "0"
      t.string :tx_hash
      t.datetime :transferred_at, null: false
      t.json :message, null: false
      t.timestamps
    end
    add_index :transfers, %i[venue transfer_id], unique: true
    add_index :transfers, :transferred_at
    add_index :transfers, :tx_hash
  end
end
