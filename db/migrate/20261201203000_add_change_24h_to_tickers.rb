# Each exchange's own 24h price change, so the Desk shows the source's figure rather than one worked out
# from however long the feeds have run (docs/feeds.md).
class AddChange24hToTickers < ActiveRecord::Migration[8.1]
  def change
    add_column :tickers, :change_24h, :float
  end
end
