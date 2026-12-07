require "openssl"

# Satoshi's Coinbase account, through Advanced Trade's REST API with a CDP key that can only view
# (docs/cost-basis.md). Reads every spot fill, newest first a page at a time, from the last one saved.
class Account::Coinbase
  include Account::Coinbase::Retail
  HOST = "api.coinbase.com".freeze
  FILLS = "/api/v3/brokerage/orders/historical/fills".freeze
  PERMISSIONS = "/api/v3/brokerage/key_permissions".freeze
  PAGE = 250
  # Coinbase allows 30 private requests a second; a sync needs far fewer.
  PAUSE = 0.2

  # From COINBASE_KEY, the key as Coinbase gives it ({"name": ..., "privateKey": ...}), or from
  # COINBASE_KEY_NAME and COINBASE_PRIVATE_KEY apart. Nil when neither is there.
  def self.from_env(env)
    name, key = env.values_at("COINBASE_KEY_NAME", "COINBASE_PRIVATE_KEY")
    name, key = JSON.parse(env["COINBASE_KEY"]).values_at("name", "privateKey") if env["COINBASE_KEY"].present?
    new(key_name: name, private_key: key) if name.present? && key.present?
  end

  def initialize(key_name:, private_key:, transport: Account.method(:send_request), pause: ->(s) { sleep(s) })
    @key_name = key_name
    # A key pasted into 1Password on one line keeps its line breaks as \n.
    @key = ec_key(private_key.gsub("\\n", "\n"))
    @transport = transport
    @pause = pause
  end

  def venue = "coinbase"

  # Saves every fill since the newest one saved (all of them, the first time): how many were new.
  def sync!(since: Fill.newest(venue), save: ->(rows) { Fill.record!(venue, rows) })
    check_view_only!
    pages(since).sum { |fills| save.call(fills.filter_map { |fill| Fill.from_coinbase(fill) }) }
  end

  # Refuses a key that can do more than view, before it reads anything: Coinbase's own answer for the key
  # (GET key_permissions) must say can_trade and can_transfer are false. A field it leaves out counts as true.
  def check_view_only!
    permissions = get(PERMISSIONS)
    powers = %w[can_trade can_transfer].reject { |power| permissions[power] == false }
    return if powers.empty?

    raise Account::Error, "coinbase: the key is not view-only (#{powers.join(", ")}), so Obelisk will not use it. " \
                          "Delete it at portal.cdp.coinbase.com and make a View key (docs/cost-basis.md, \"The keys\")."
  end

  # Each page of fills, as Coinbase sent them, until a page comes back without a cursor to the next.
  def pages(since)
    Enumerator.new do |out|
      cursor = nil
      loop do
        page = get(FILLS, query(since, cursor))
        out << page.fetch("fills", [])
        break if (cursor = page["cursor"]).blank? || page.fetch("fills", []).empty?

        @pause.call(PAUSE)
      end
    end
  end

  # The JWT Coinbase asks for on each request (ES256, two minutes), for `method` on `path`.
  def token(method, path, now: Time.now.to_i)
    header = { alg: "ES256", kid: @key_name, nonce: SecureRandom.hex(16), typ: "JWT" }
    claims = { sub: @key_name, iss: "cdp", nbf: now, exp: now + 120, uri: "#{method} #{HOST}#{path}" }
    signing_input = [ header, claims ].map { |part| base64url(JSON.generate(part)) }.join(".")
    "#{signing_input}.#{base64url(raw_signature(signing_input))}"
  end

  private

  def query(since, cursor)
    { product_types: "SPOT", limit: PAGE, start_sequence_timestamp: since&.utc&.iso8601(6), cursor: cursor }.compact
  end

  def get(path, params = {})
    uri = URI::HTTPS.build(host: HOST, path: path, query: params.presence && URI.encode_www_form(params))
    request = Net::HTTP::Get.new(uri, "Authorization" => "Bearer #{token("GET", path)}",
                                      "Accept" => "application/json")
    @transport.call(uri, request)
  end

  # A JWT's ES256 signature is r and s side by side, 32 bytes each, not the DER OpenSSL gives.
  def raw_signature(input)
    der = OpenSSL::ASN1.decode(@key.sign("SHA256", input))
    der.value.map { |n| n.value.to_s(2).rjust(32, "\0") }.join
  end

  # Coinbase's APIs sign with ES256 only. A key made with the portal's other choice, Ed25519, is not a PEM, and
  # OpenSSL takes it for a curve's name; say what to do instead.
  def ec_key(pem)
    OpenSSL::PKey::EC.new(pem)
  rescue OpenSSL::PKey::PKeyError
    raise Account::Error, "coinbase: the key's privateKey is not an ECDSA key (-----BEGIN EC PRIVATE KEY-----). " \
                          "Make a new View key with signature algorithm ECDSA (docs/cost-basis.md, \"The keys\")."
  end

  def base64url(bytes) = Base64.urlsafe_encode64(bytes, padding: false)
end
