# Import each source independently: Advanced Trade being unavailable must not hide regular buys.
module AccountSync::Importing
  extend ActiveSupport::Concern

  def import(account, writer)
    counts = {}
    errors = []
    capture(:fills_added, counts, errors) { import_fills(account, writer, counts) }
    if account.respond_to?(:sync_transactions!)
      capture(:transactions_added, counts, errors) { import_transactions(account, writer, counts) }
    end
    writer.ask { finish!(counts, errors) }
    errors.empty? ? counts.values.sum : errors.join("; ")
  end

  def finish!(counts, errors)
    changes = { state: errors.empty? ? "complete" : "failed", finished_at: Time.current,
                fills_added: counts.fetch(:fills_added, 0), transactions_added: counts.fetch(:transactions_added, 0),
                error: errors.presence&.join("; ")&.first(1000) }
    changes[:last_synced_at] = Time.current if errors.empty?
    update!(changes)
  end

  private

  def capture(source, counts, errors)
    counts[source] = yield
  rescue StandardError => e
    errors << "#{source == :fills_added ? "Exchange fills" : "Coinbase app purchases"}: #{safe_error(e)}"
  end

  # Only a complete page walk advances the watermark. Otherwise newest-first partial imports
  # would cause the next retry to skip the older pages that have never been read.
  def import_fills(account, writer, counts)
    save = ->(rows) { count_saved(counts, :fills_added) { writer.ask { Fill.record!(account.venue, rows) } } }
    added = account.sync!(since: fills_through, save: save)
    writer.ask { update!(fills_through: Fill.newest(account.venue)) }
    added
  end

  def import_transactions(account, writer, counts)
    save = ->(rows) { count_saved(counts, :transactions_added) { writer.ask { AccountTransaction.record!(rows) } } }
    account.sync_transactions!(save: save)
  end

  def count_saved(counts, source)
    added = yield
    counts[source] = counts.fetch(source, 0) + added
    added
  end

  # Parsing errors can include source content or key JSON. Only intentional account errors are shown.
  def safe_error(error)
    error.is_a?(Account::Error) ? error.message : "#{error.class}: could not read account history"
  end
end
