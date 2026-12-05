namespace :backfill do
  desc "Fill in the last HOURS (72) of every watched market from the exchanges' public trade history (Backfill)"
  task trades: :environment do
    hours = Integer(ENV.fetch("HOURS", Backfill::HOURS))
    abort "HOURS must be from 1 to 168; a market's whole history is bin/history's." unless hours.between?(1, 168)

    $stdout.sync = true
    backfill = Backfill.watched(hours: hours, log: ->(line) { puts line })
    puts "Backfilling #{hours}h, #{backfill.from.utc.iso8601} to #{backfill.to.utc.iso8601}" \
         "#{" (candles only: trades are kept on PostgreSQL)" unless Timescale.enabled?}"
    results = backfill.run
    puts "Done: #{results.sum(&:saved)} trades and #{results.sum(&:candles)} minutes added."
    exit 1 if results.any?(&:error)
  end
end
