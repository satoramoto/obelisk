class CreateBackfillRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :backfill_runs do |t|
      t.datetime :from, null: false
      t.datetime :to, null: false
      t.string :state, null: false, default: "reading"
      t.json :markets, null: false, default: []
      t.timestamps
    end
  end
end
