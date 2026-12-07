# Regular Coinbase app transactions are separate from Advanced Trade fills. Read zero-balance
# accounts too: an asset sold in full still has history. Re-read to refresh pending transactions.
module Account::Coinbase::Retail
  # v2 permits 10,000 requests/hour; at most 9,000 here, before the five-minute cycle wait.
  RETAIL_PAUSE = 0.4

  def sync_transactions!(save: AccountTransaction.method(:record!))
    check_view_only!
    v2_pages("/v2/accounts").sum do |accounts|
      accounts.sum { |account| read_transactions(account.fetch("id"), save) }
    end
  end

  private

  def read_transactions(id, save)
    v2_pages("/v2/accounts/#{id}/transactions").sum do |transactions|
      save.call(transactions.filter_map { |row| AccountTransaction.read(id, row) })
    end
  end

  def v2_pages(path)
    Enumerator.new do |out|
      seen = {}
      while path.present?
        raise Account::Error, "coinbase: repeated history cursor" if seen[path]

        seen[path] = true
        page = v2_page(path)
        out << page.fetch("data")
        path = page.dig("pagination", "next_uri")
      end
    end
  end

  def v2_page(path)
    uri = URI.parse(path)
    unless uri.scheme.nil? && uri.host.nil? && uri.path.match?(%r{\A/v2/accounts(?:/[a-zA-Z0-9-]+/transactions)?\z})
      raise Account::Error, "coinbase: unexpected history cursor"
    end

    @pause.call(RETAIL_PAUSE)
    get(uri.path, URI.decode_www_form(uri.query || "").to_h.merge("limit" => "100"))
  end
end
