# Each exchange's WebSocket feed as the feeds process last saw it: whether it is connected, when it
# last heard anything, and how many messages and reconnects it has counted. The reading age a page or
# a gauge shows is now less last_message_at.
class CreateFeeds < ActiveRecord::Migration[8.1]
  def change
    create_table :feeds do |t|
      t.string :exchange, null: false, index: { unique: true }
      t.string :state, null: false, default: "idle"
      t.datetime :connected_at, precision: 6
      t.datetime :last_message_at, precision: 6
      t.integer :messages, null: false, default: 0
      t.integer :reconnects, null: false, default: 0
      t.integer :gaps, null: false, default: 0
      t.string :last_error
      t.datetime :failed_at, precision: 6
      t.timestamps
    end
  end
end
