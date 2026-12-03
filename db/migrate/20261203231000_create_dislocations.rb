# Each time one exchange's bid for a coin rose above another's ask, walked through both books for at
# least Arbitrage::Ladder::OPEN_SIZE dollars (Dislocation, docs/arbitrage.md): when it opened and
# closed, and how wide and deep it got. Ours, worked out from the books the feeds saved.
class CreateDislocations < ActiveRecord::Migration[8.1]
  def change
    create_table :dislocations do |t|
      t.string :base, null: false
      t.string :buy_exchange, null: false
      t.string :sell_exchange, null: false
      t.datetime :opened_at, null: false
      t.datetime :last_seen_at, null: false
      t.datetime :closed_at
      t.float :peak_bps, null: false
      t.datetime :peak_at, null: false
      t.integer :peak_size, null: false
      t.timestamps
    end
    add_index :dislocations, :opened_at
    add_index :dislocations, %i[base buy_exchange sell_exchange], unique: true, where: "closed_at IS NULL",
                                                                  name: "index_dislocations_open"
  end
end
