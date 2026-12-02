# Trades and quotes as hypertables, their compression and retention, and the continuous aggregates
# the signals read (Timescale, docs/timescale.md). PostgreSQL only: on SQLite this does nothing.
# Timescale.setup! is idempotent; `bin/rails timescale:setup` applies it again after a setting changes.
class SetUpTimescale < ActiveRecord::Migration[8.1]
  def up
    Timescale.setup!(connection) if Timescale.postgres?(connection)
  end

  # A hypertable cannot be made a plain table again in place.
  def down
    return unless Timescale.postgres?(connection)

    raise ActiveRecord::IrreversibleMigration,
          "trades and quotes are hypertables now"
  end
end
