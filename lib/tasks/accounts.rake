# Satoshi's own fills from the exchanges (docs/cost-basis.md). The keys come from 1Password for this one
# run: op run --env-file=config/accounts.env -- bin/rails accounts:sync
namespace :accounts do
  desc "Import private fills and Coinbase app buys/sells with configured read-only keys"
  task sync: :environment do
    connected = AccountSync::VENUES.any? { |venue| AccountSync.connected?(venue) }
    abort "No exchange keys in the environment: run it under op run --env-file=config/accounts.env." unless connected
    AccountSync.sync!.each { |venue, result| puts "#{venue}: #{result}" }
  end
end
