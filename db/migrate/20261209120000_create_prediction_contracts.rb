class CreatePredictionContracts < ActiveRecord::Migration[8.1]
  def change
    create_table :prediction_contracts do |t|
      t.string :exchange, null: false
      t.string :symbol, null: false
      t.references :market, foreign_key: true
      t.string :event_id, null: false
      t.string :question, null: false
      t.string :outcome, null: false
      t.string :counterpart_symbol
      t.datetime :close_at
      t.datetime :resolved_at
      t.string :status, null: false, default: "open"
      t.string :settlement_price
      t.json :metadata, null: false, default: {}
      t.timestamps
    end

    add_contract_indexes
  end

  private

  def add_contract_indexes
    add_index :prediction_contracts, %i[exchange symbol], unique: true
    add_index :prediction_contracts, :event_id
    add_index :prediction_contracts, :status
  end
end
