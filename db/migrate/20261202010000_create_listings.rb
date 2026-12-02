# Every market each exchange lists, read from its own catalog (Catalog): what the pair browser offers.
class CreateListings < ActiveRecord::Migration[8.1]
  def change
    create_table :listings do |t|
      t.string :exchange, null: false
      t.string :symbol, null: false
      t.string :base, null: false
      t.string :quote, null: false
      t.string :name
      t.timestamps
    end
    add_index :listings, %i[exchange symbol], unique: true
    add_index :listings, %i[base quote]
  end
end
