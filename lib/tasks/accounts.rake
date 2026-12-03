# Satoshi's own fills from the exchanges (docs/cost-basis.md). The keys come from 1Password for this one
# run: op run --env-file=config/accounts.env -- bin/rails accounts:sync
namespace :accounts do
  desc "Pull every new fill from each exchange whose read-only key is in the environment"
  task sync: :environment do
    accounts = Account.configured
    abort "No exchange keys in the environment: run it under op run --env-file=config/accounts.env." if accounts.empty?
    Account.sync!(accounts).each { |venue, result| puts "#{venue}: #{result}" }
  end
end
