class AddPersonalTradeHistory < ActiveRecord::Migration[8.1]
  def up
    create_transactions
    create_syncs
    add_index :fills, %i[executed_at id]
  end

  def down
    remove_index :fills, %i[executed_at id]
    drop_table :account_syncs
    drop_table :account_transactions
  end

  private

  def create_transactions
    create_table :account_transactions do |t|
      t.string :account_id, null: false
      t.string :transaction_id, null: false
      t.string :kind, null: false
      t.string :status, null: false
      t.string :currency, null: false
      t.text :amount, null: false
      t.string :native_currency, null: false
      t.text :native_amount, null: false
      t.datetime :executed_at, null: false
      t.json :message, null: false
      t.timestamps
    end
    add_index :account_transactions, :transaction_id, unique: true
    add_index :account_transactions, :executed_at
  end

  def create_syncs
    create_table :account_syncs do |t|
      t.string :venue, null: false
      t.string :state, null: false, default: "not_connected"
      t.datetime :started_at
      t.datetime :finished_at
      t.datetime :last_synced_at
      t.datetime :fills_through
      t.integer :fills_added, null: false, default: 0
      t.integer :transactions_added, null: false, default: 0
      t.text :error
      t.timestamps
    end
    add_index :account_syncs, :venue, unique: true
  end
end
