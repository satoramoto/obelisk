# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_09_120200) do
  create_table "account_syncs", force: :cascade do |t|
    t.string "venue", null: false
    t.string "state", default: "not_connected", null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "last_synced_at"
    t.datetime "fills_through"
    t.integer "fills_added", default: 0, null: false
    t.integer "transactions_added", default: 0, null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["venue"], name: "index_account_syncs_on_venue", unique: true
  end

  create_table "account_transactions", force: :cascade do |t|
    t.string "account_id", null: false
    t.string "transaction_id", null: false
    t.string "kind", null: false
    t.string "status", null: false
    t.string "currency", null: false
    t.text "amount", null: false
    t.string "native_currency", null: false
    t.text "native_amount", null: false
    t.datetime "executed_at", null: false
    t.json "message", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["executed_at"], name: "index_account_transactions_on_executed_at"
    t.index ["transaction_id"], name: "index_account_transactions_on_transaction_id", unique: true
  end

  create_table "backfill_runs", force: :cascade do |t|
    t.datetime "from", null: false
    t.datetime "to", null: false
    t.string "state", default: "reading", null: false
    t.json "markets", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "backtest_equity_points", force: :cascade do |t|
    t.integer "backtest_run_id", null: false
    t.datetime "at", null: false
    t.string "cash", null: false
    t.string "positions_value", null: false
    t.string "equity", null: false
    t.float "drawdown_pct", default: 0.0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["backtest_run_id", "at"], name: "index_backtest_equity_points_on_backtest_run_id_and_at", unique: true
    t.index ["backtest_run_id"], name: "index_backtest_equity_points_on_backtest_run_id"
  end

  create_table "backtest_runs", force: :cascade do |t|
    t.string "strategy", null: false
    t.json "params", default: {}, null: false
    t.json "market_ids", default: [], null: false
    t.datetime "from_at", null: false
    t.datetime "to_at", null: false
    t.string "split", default: "dev", null: false
    t.string "status", default: "pending", null: false
    t.string "initial_cash", default: "10000", null: false
    t.json "summary", default: {}, null: false
    t.text "error"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_backtest_runs_on_status"
    t.index ["strategy", "created_at"], name: "index_backtest_runs_on_strategy_and_created_at"
  end

  create_table "backtest_trades", force: :cascade do |t|
    t.integer "backtest_run_id", null: false
    t.integer "market_id", null: false
    t.string "side", null: false
    t.string "price", null: false
    t.string "quantity", null: false
    t.string "fee", default: "0", null: false
    t.float "slippage_bps", default: 0.0, null: false
    t.string "realized_pnl"
    t.datetime "executed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["backtest_run_id", "executed_at"], name: "index_backtest_trades_on_backtest_run_id_and_executed_at"
    t.index ["backtest_run_id"], name: "index_backtest_trades_on_backtest_run_id"
    t.index ["market_id"], name: "index_backtest_trades_on_market_id"
  end

  create_table "book_snapshots", force: :cascade do |t|
    t.integer "market_id", null: false
    t.json "bids", default: [], null: false
    t.json "asks", default: [], null: false
    t.datetime "observed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["market_id"], name: "index_book_snapshots_on_market_id", unique: true
  end

  create_table "candles", force: :cascade do |t|
    t.integer "market_id", null: false
    t.integer "interval", null: false
    t.datetime "opened_at", null: false
    t.float "open", null: false
    t.float "high", null: false
    t.float "low", null: false
    t.float "close", null: false
    t.float "volume", default: 0.0, null: false
    t.integer "trades", default: 0, null: false
    t.float "bid_close"
    t.float "ask_close"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["interval", "opened_at"], name: "index_candles_on_interval_and_opened_at"
    t.index ["market_id", "interval", "opened_at"], name: "index_candles_on_market_id_and_interval_and_opened_at", unique: true
  end

  create_table "dislocations", force: :cascade do |t|
    t.string "base", null: false
    t.string "buy_exchange", null: false
    t.string "sell_exchange", null: false
    t.datetime "opened_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "closed_at"
    t.float "peak_bps", null: false
    t.datetime "peak_at", null: false
    t.integer "peak_size", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["base", "buy_exchange", "sell_exchange"], name: "index_dislocations_open", unique: true, where: "closed_at IS NULL"
    t.index ["opened_at"], name: "index_dislocations_on_opened_at"
  end

  create_table "feeds", force: :cascade do |t|
    t.string "exchange", null: false
    t.string "state", default: "idle", null: false
    t.datetime "connected_at"
    t.datetime "last_message_at"
    t.integer "messages", default: 0, null: false
    t.integer "reconnects", default: 0, null: false
    t.integer "gaps", default: 0, null: false
    t.string "last_error"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exchange"], name: "index_feeds_on_exchange", unique: true
  end

  create_table "fills", force: :cascade do |t|
    t.string "venue", null: false
    t.string "fill_id", null: false
    t.string "order_id"
    t.string "symbol", null: false
    t.string "base", null: false
    t.string "quote", null: false
    t.string "side", null: false
    t.string "quantity", null: false
    t.string "price", null: false
    t.string "fee", default: "0", null: false
    t.string "fee_asset"
    t.datetime "executed_at", null: false
    t.json "message", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["executed_at", "id"], name: "index_fills_on_executed_at_and_id"
    t.index ["executed_at"], name: "index_fills_on_executed_at"
    t.index ["venue", "fill_id"], name: "index_fills_on_venue_and_fill_id", unique: true
  end

  create_table "listings", force: :cascade do |t|
    t.string "exchange", null: false
    t.string "symbol", null: false
    t.string "base", null: false
    t.string "quote", null: false
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["base", "quote"], name: "index_listings_on_base_and_quote"
    t.index ["exchange", "symbol"], name: "index_listings_on_exchange_and_symbol", unique: true
  end

  create_table "markets", force: :cascade do |t|
    t.string "exchange", null: false
    t.string "symbol", null: false
    t.string "base", null: false
    t.string "quote", null: false
    t.string "asset_class", default: "crypto", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["base", "quote"], name: "index_markets_on_base_and_quote"
    t.index ["exchange", "symbol"], name: "index_markets_on_exchange_and_symbol", unique: true
  end

  create_table "prediction_contracts", force: :cascade do |t|
    t.string "exchange", null: false
    t.string "symbol", null: false
    t.integer "market_id"
    t.string "event_id", null: false
    t.string "question", null: false
    t.string "outcome", null: false
    t.string "counterpart_symbol"
    t.datetime "close_at"
    t.datetime "resolved_at"
    t.string "status", default: "open", null: false
    t.string "settlement_price"
    t.json "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_prediction_contracts_on_event_id"
    t.index ["exchange", "symbol"], name: "index_prediction_contracts_on_exchange_and_symbol", unique: true
    t.index ["market_id"], name: "index_prediction_contracts_on_market_id"
    t.index ["status"], name: "index_prediction_contracts_on_status"
  end

  create_table "quotes", id: false, force: :cascade do |t|
    t.integer "market_id", null: false
    t.datetime "sampled_at", null: false
    t.datetime "observed_at", null: false
    t.float "bid", null: false
    t.float "bid_size"
    t.float "ask", null: false
    t.float "ask_size"
    t.index ["market_id", "sampled_at"], name: "index_quotes_on_market_id_and_sampled_at", unique: true
    t.index ["sampled_at"], name: "index_quotes_on_sampled_at"
  end

  create_table "tickers", force: :cascade do |t|
    t.integer "market_id", null: false
    t.float "bid"
    t.float "bid_size"
    t.float "ask"
    t.float "ask_size"
    t.float "last"
    t.float "volume_24h"
    t.datetime "observed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "change_24h"
    t.index ["market_id"], name: "index_tickers_on_market_id", unique: true
  end

  create_table "trade_histories", force: :cascade do |t|
    t.integer "market_id", null: false
    t.bigint "newest_trade_id"
    t.bigint "oldest_trade_id"
    t.datetime "oldest_traded_at"
    t.datetime "completed_at"
    t.bigint "pages", default: 0, null: false
    t.bigint "trades_read", default: 0, null: false
    t.bigint "trades_saved", default: 0, null: false
    t.string "last_error"
    t.datetime "last_error_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "direction", default: "backward", null: false
    t.string "cursor"
    t.string "newest_cursor"
    t.datetime "newest_traded_at"
    t.boolean "source_exhausted", default: false, null: false
    t.bigint "candles_added", default: 0, null: false
    t.index ["market_id"], name: "index_trade_histories_on_market_id", unique: true
  end

  create_table "trades", force: :cascade do |t|
    t.integer "market_id", null: false
    t.string "trade_id", null: false
    t.string "side", null: false
    t.float "price", null: false
    t.float "size", null: false
    t.datetime "traded_at", null: false
    t.datetime "created_at", null: false
    t.index ["market_id", "trade_id", "traded_at"], name: "index_trades_on_market_id_and_trade_id_and_traded_at", unique: true
    t.index ["market_id", "traded_at"], name: "index_trades_on_market_id_and_traded_at"
    t.index ["traded_at"], name: "index_trades_on_traded_at"
  end

  create_table "transfers", force: :cascade do |t|
    t.string "venue", null: false
    t.string "transfer_id", null: false
    t.string "asset", null: false
    t.string "direction", null: false
    t.string "quantity", null: false
    t.string "fee", default: "0", null: false
    t.string "tx_hash"
    t.datetime "transferred_at", null: false
    t.json "message", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["transferred_at"], name: "index_transfers_on_transferred_at"
    t.index ["tx_hash"], name: "index_transfers_on_tx_hash"
    t.index ["venue", "transfer_id"], name: "index_transfers_on_venue_and_transfer_id", unique: true
  end

  create_table "watches", force: :cascade do |t|
    t.string "base", null: false
    t.string "quote", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["base", "quote"], name: "index_watches_on_base_and_quote", unique: true
  end

  add_foreign_key "backtest_equity_points", "backtest_runs"
  add_foreign_key "backtest_trades", "backtest_runs"
  add_foreign_key "backtest_trades", "markets"
  add_foreign_key "book_snapshots", "markets"
  add_foreign_key "candles", "markets"
  add_foreign_key "prediction_contracts", "markets"
  add_foreign_key "quotes", "markets"
  add_foreign_key "tickers", "markets"
  add_foreign_key "trade_histories", "markets"
  add_foreign_key "trades", "markets"
end
