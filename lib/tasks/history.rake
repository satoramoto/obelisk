# Each market's trade history, read back to its first trade by bin/history (docs/history.md).
namespace :history do
  desc "Show how far back each market's trades have been read, and with MISSING=1 how many ids are missing"
  task status: :environment do
    TradeHistory.with_market.order(:id).each do |history|
      puts history
      puts "  #{history.missing} trade ids missing between the oldest and newest read" if ENV["MISSING"]
    end
  end
end
