require "async"

# The desktop's private history import. One reactor owns network I/O; a Tape writer owns database
# work so sockets never wait on SQLite. No keys are saved here. A failed source retries next cycle.
class AccountSync < ApplicationRecord
  include AccountSync::Importing

  INTERVAL = 300
  VENUES = %w[coinbase kraken].freeze
  STATES = %w[not_connected syncing complete failed].freeze

  validates :venue, inclusion: { in: VENUES }, uniqueness: true
  validates :state, inclusion: { in: STATES }
  scope :ordered, -> { order(:venue) }

  def self.connected?(venue, env = ENV)
    if venue == "coinbase"
      env["COINBASE_KEY"].present? || (env["COINBASE_KEY_NAME"].present? && env["COINBASE_PRIVATE_KEY"].present?)
    else
      env["KRAKEN_API_KEY"].present? && env["KRAKEN_PRIVATE_KEY"].present?
    end
  end

  def self.statuses(env = ENV)
    saved = ordered.index_by(&:venue)
    VENUES.map { |venue| (saved[venue] || new(venue: venue)).status(connected?(venue, env)) }
  end

  def status(connected)
    { venue: venue, connected: connected, state: connected ? display_state : "not_connected",
      last_synced_at: last_synced_at, started_at: started_at, error: connected ? error : nil,
      fills_added: fills_added || 0, transactions_added: transactions_added || 0 }
  end

  def display_state = state == "not_connected" ? "ready" : state

  # A slow import finishes before the five-minute wait starts. Never overlaps its own runs.
  def self.run
    writer = Tape::Writer.new(ids: {}).start
    Sync do |task|
      loop do
        sync!(writer: writer)
        task.sleep(INTERVAL)
      end
    end
  ensure
    writer&.stop
  end

  def self.sync!(env: ENV, writer: nil, adapters: [ Account::Coinbase, Account::Kraken ])
    owned_writer = writer.nil?
    writer ||= Tape::Writer.new(ids: {}).start
    Sync do |task|
      adapters.map { |adapter| task.async { sync_account(adapter, env, writer) } }.map(&:wait).to_h
    end
  ensure
    writer&.stop if owned_writer
  end

  def self.sync_account(adapter, env, writer)
    venue = adapter.name.demodulize.underscore
    row = writer.ask { find_or_create_by!(venue: venue) }
    [ venue, row.read_account(adapter, env, writer) ]
  end
  private_class_method :sync_account

  def disconnected(writer)
    writer.ask { update!(state: "not_connected", error: nil) }
    0
  end

  def read_account(adapter, env, writer)
    account = adapter.from_env(env)
    return disconnected(writer) unless account

    writer.ask { update!(state: "syncing", started_at: Time.current, finished_at: nil, error: nil) }
    import(account, writer)
  rescue StandardError => e
    message = safe_error(e)
    writer.ask { finish!({}, [ message ]) }
    message
  end
end
