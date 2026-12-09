require "base64"
require "openssl"

# Builds Kalshi v2 RSA-PSS SHA256 authentication headers for authenticated WebSocket connections
# (docs/prediction-markets.md, "Kalshi").
class Exchange::Kalshi::Auth
  WS_PATH = "/trade-api/ws/v2".freeze

  def initialize(api_key_id:, private_key:)
    @api_key_id = api_key_id
    @private_key = private_key
  end

  def blank? = @api_key_id.blank? || @private_key.blank?

  def ws_headers(now: Time.current)
    timestamp = (now.to_r * 1000).to_i.to_s
    signature = sign("#{timestamp}GET#{WS_PATH}")
    { "KALSHI-ACCESS-KEY" => @api_key_id,
      "KALSHI-ACCESS-TIMESTAMP" => timestamp,
      "KALSHI-ACCESS-SIGNATURE" => signature }
  end

  private

  def sign(payload)
    rsa = @private_key.is_a?(OpenSSL::PKey::RSA) ? @private_key : OpenSSL::PKey::RSA.new(@private_key)
    raw = rsa.sign_pss("SHA256", payload, salt_length: :digest, mgf1_hash: "SHA256")
    Base64.strict_encode64(raw)
  end
end
