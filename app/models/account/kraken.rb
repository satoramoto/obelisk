require "openssl"

# Satoshi's Kraken account, through its Spot REST API with a key that can only query (docs/cost-basis.md).
# Reads every trade from TradesHistory, a page at a time, from the last one saved. Kraken names pairs its
# own way (XXBTZUSD); its public AssetPairs says which coins each one trades.
class Account::Kraken
  HOST = "api.kraken.com".freeze
  TRADES = "/0/private/TradesHistory".freeze
  PAIRS = "/0/public/AssetPairs".freeze
  # Kraken has no call that says what a key may do, so the guard asks two things a query-only key is
  # refused: the withdrawal methods (a read that needs Withdraw) and an order Kraken only validates and
  # never trades (`validate`), for no volume besides (Create & modify orders).
  WITHDRAW_METHODS = "/0/private/WithdrawMethods".freeze
  ADD_ORDER = "/0/private/AddOrder".freeze
  NO_ORDER = { pair: "XBTUSD", type: "buy", ordertype: "market", volume: "0", validate: true }.freeze
  # Kraken's answer to a key without the permission an endpoint needs.
  DENIED = "EGeneral:Permission denied".freeze
  PAGE = 100
  # A history call costs 2 of the starter tier's 15 points, which come back at 0.33 a second.
  PAUSE = 6
  # Kraken's older names for coins, as AssetPairs' wsname still spells them.
  COINS = { "XBT" => "BTC", "XDG" => "DOGE" }.freeze

  def self.from_env(env)
    key, secret = env.values_at("KRAKEN_API_KEY", "KRAKEN_PRIVATE_KEY")
    new(api_key: key, private_key: secret) if key.present? && secret.present?
  end

  def initialize(api_key:, private_key:, transport: Account.method(:send_request), pause: ->(s) { sleep(s) })
    @api_key = api_key
    @secret = Base64.strict_decode64(private_key)
    @transport = transport
    @pause = pause
    @nonce = 0
  end

  def venue = "kraken"

  # Saves every trade since the newest one saved (all of them, the first time): how many were new.
  def sync!(since: Fill.newest(venue), save: ->(rows) { Fill.record!(venue, rows) })
    check_query_only!
    names = coins
    pages(since).sum do |trades|
      save.call(trades.filter_map { |txid, trade| Fill.from_kraken(txid, trade, names) })
    end
  end

  # Refuses a key that can withdraw or trade, before it reads anything. Only Kraken's DENIED passes; any
  # other answer, an error or a result, means the key may. Withdraw is asked first, so a key that can
  # withdraw is never sent an order at all.
  def check_query_only!
    { "withdraw" => [ WITHDRAW_METHODS, {} ], "trade" => [ ADD_ORDER, NO_ORDER ] }.each do |power, (path, params)|
      next if call(path, params)["error"] == [ DENIED ]

      raise Account::Error, "kraken: the key can #{power}, so Obelisk will not use it. Delete it under Settings, " \
                            "Connections & API, and make one that can only query (docs/cost-basis.md, \"The keys\")."
    end
  end

  # Each page of trades, as Kraken sent them, until a page has no cursor.next.
  def pages(since)
    Enumerator.new do |out|
      cursor = nil
      loop do
        result = post(TRADES, query(since, cursor))
        out << result.fetch("trades", {})
        break if (cursor = result.dig("cursor", "next")).blank?

        @pause.call(PAUSE)
      end
    end
  end

  # Each pair's coins, by every name Kraken gives the pair: { "XXBTZUSD" => ["BTC", "USD"], "XBTUSD" => ... }.
  def coins
    pairs = answer(@transport.call(URI::HTTPS.build(host: HOST, path: PAIRS), Net::HTTP::Get.new(PAIRS)))
    pairs.each_with_object({}) do |(key, pair), names|
      next unless pair["wsname"]

      coins = pair["wsname"].split("/").map { |coin| COINS.fetch(coin, coin) }
      names[key] = names[pair["altname"]] = coins
    end
  end

  # API-Sign: HMAC-SHA512, keyed with the decoded secret, of the path and SHA-256 of nonce and body.
  def sign(path, nonce, body)
    Base64.strict_encode64(OpenSSL::HMAC.digest("SHA512", @secret,
                                                path + OpenSSL::Digest.digest("SHA256", "#{nonce}#{body}")))
  end

  private

  def query(since, cursor)
    { with_cursor: true, limit: PAGE, start: since&.to_r&.floor, cursor: cursor }.compact
  end

  def post(path, params) = answer(call(path, params))

  # Kraken's whole answer to a signed POST, errors and all.
  def call(path, params)
    nonce = next_nonce
    body = URI.encode_www_form({ nonce: nonce }.merge(params))
    request = Net::HTTP::Post.new(path, "API-Key" => @api_key, "API-Sign" => sign(path, nonce, body),
                                        "Content-Type" => "application/x-www-form-urlencoded")
    request.body = body
    @transport.call(URI::HTTPS.build(host: HOST, path: path), request)
  end

  # Kraken's errors come back in a 200, in `error`.
  def answer(response)
    raise Account::Error, "kraken: #{response["error"].join(", ")}" if response["error"].present?

    response.fetch("result")
  end

  # Always more than the last one, as Kraken requires, even within a millisecond.
  def next_nonce = @nonce = [ Process.clock_gettime(Process::CLOCK_REALTIME, :millisecond), @nonce + 1 ].max
end
