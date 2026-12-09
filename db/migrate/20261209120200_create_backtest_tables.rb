class CreateBacktestTables < ActiveRecord::Migration[8.1]
  def change
    create_backtest_runs
    create_backtest_trades
    create_backtest_equity_points
  end

  private

  def create_backtest_runs
    create_table :backtest_runs do |t|
      t.string :strategy, null: false
      t.json :params, null: false, default: {}
      t.json :market_ids, null: false, default: []
      t.datetime :from_at, null: false
      t.datetime :to_at, null: false
      t.string :split, null: false, default: "dev"
      t.string :status, null: false, default: "pending"
      t.string :initial_cash, null: false, default: "10000"
      t.json :summary, null: false, default: {}
      t.text :error
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end

    add_index :backtest_runs, %i[strategy created_at]
    add_index :backtest_runs, :status
  end

  def create_backtest_trades
    create_table :backtest_trades do |t|
      t.references :backtest_run, null: false, foreign_key: true
      t.references :market, null: false, foreign_key: true
      t.string :side, null: false
      t.string :price, null: false
      t.string :quantity, null: false
      t.string :fee, null: false, default: "0"
      t.float :slippage_bps, null: false, default: 0.0
      t.string :realized_pnl
      t.datetime :executed_at, null: false
      t.timestamps
    end

    add_index :backtest_trades, %i[backtest_run_id executed_at]
  end

  def create_backtest_equity_points
    create_table :backtest_equity_points do |t|
      t.references :backtest_run, null: false, foreign_key: true
      t.datetime :at, null: false
      t.string :cash, null: false
      t.string :positions_value, null: false
      t.string :equity, null: false
      t.float :drawdown_pct, null: false, default: 0.0
      t.timestamps
    end

    add_index :backtest_equity_points, %i[backtest_run_id at], unique: true
  end
end
