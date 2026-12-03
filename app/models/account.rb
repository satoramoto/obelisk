require "net/http"

# Satoshi's own accounts on the exchanges, read with read-only keys (docs/cost-basis.md, "The keys"):
# Account::Coinbase and Account::Kraken pull every fill into Fill. The keys come from the environment,
# put there for one run by `op run --env-file=config/accounts.env -- bin/rails accounts:sync`; Obelisk
# never stores one.
module Account
  TIMEOUT = 20

  class Error < StandardError; end

  # Every account whose keys are in `env`, each ready to sync.
  def self.configured(env = ENV)
    [ Coinbase, Kraken ].filter_map { |account| account.from_env(env) }
  end

  # Syncs every configured account: { venue => fills added, or the error that stopped it }. One account
  # failing leaves the others' fills saved.
  def self.sync!(accounts = configured)
    accounts.to_h do |account|
      [ account.venue, account.sync! ]
    rescue StandardError => e
      [ account.venue, "#{e.class}: #{e.message}" ]
    end
  end

  # Sends `request` to `uri` and answers its JSON. Amounts come as strings, read as BigDecimal by Fill::Reading.
  # Anything but a 2xx raises, with the body, which is where the exchanges say what was wrong.
  def self.send_request(uri, request)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT,
                                                   read_timeout: TIMEOUT) do |http|
      http.request(request)
    end
    unless response.is_a?(Net::HTTPSuccess)
      raise Error, "#{uri.host} answered #{response.code}: #{response.body.to_s[0, 300]}"
    end

    JSON.parse(response.body)
  end
end
