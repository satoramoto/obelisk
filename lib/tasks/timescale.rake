# TimescaleDB on PostgreSQL (docs/timescale.md).
namespace :timescale do
  desc "Apply Timescale's hypertables, policies and aggregates again, e.g. after changing OBELISK_HOT"
  task setup: :environment do
    connection = ActiveRecord::Base.connection
    abort "Timescale runs on PostgreSQL only (OBELISK_DATABASE=postgres)." unless Timescale.postgres?(connection)
    Timescale.setup!(connection)
    puts "Timescale: trade chunks of #{Timescale::TRADE_CHUNK} kept for good, quote chunks of #{Timescale::CHUNK} " \
         "kept #{Timescale::RAW_RETENTION}, hot for #{Timescale::HOT}."
  end

  desc "Show each hypertable's chunks, how much is compressed, and the background jobs"
  task status: :environment do
    abort "Timescale runs on PostgreSQL only (OBELISK_DATABASE=postgres)." unless Timescale.enabled?
    Timescale.status.each { |line| puts line }
  end
end
