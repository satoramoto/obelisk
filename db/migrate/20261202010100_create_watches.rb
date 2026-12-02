# The pairs the person watches: the feeds subscribe to these on every exchange that lists them, and to
# nothing else.
class CreateWatches < ActiveRecord::Migration[8.1]
  def change
    create_table :watches do |t|
      t.string :base, null: false
      t.string :quote, null: false
      t.timestamps
    end
    add_index :watches, %i[base quote], unique: true
  end
end
