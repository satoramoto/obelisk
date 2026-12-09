# Each market's trade history, read until exhausted by bin/history (docs/history.md).
namespace :history do
  desc "Show how far each market's trades have been read, and with MISSING=1 how many ids are missing"
  task status: :environment do
    TradeHistory.ordered.each do |history|
      puts history
      if ENV["MISSING"] && (gap = history.missing)
        puts "  #{gap} trade ids missing between the oldest and newest read"
      end
    end
  end
end
