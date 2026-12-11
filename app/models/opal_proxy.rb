require "net/http"
require "open3"

# Read-only proxy from Obelisk Worlds to Opal's edge-1 /graphql endpoint.
# Uses OPAL_READ_TOKEN (or 1Password service account via OP_SERVICE_ACCOUNT_TOKEN); never prompts
# the desktop 1Password app and never sends mutations or subscriptions.
class OpalProxy
  DEFAULT_ENDPOINT = "https://ifso.wtf/graphql".freeze
  GQL_TOKENS = /#[^\r\n]*|"""[\s\S]*?"""|"(?:\\.|[^"\\])*"|[_A-Za-z][_0-9A-Za-z]*/
  FORBIDDEN_OPS = %w[mutation subscription].freeze

  class ReadOnlyError < StandardError; end
  class UnavailableError < StandardError; end

  def self.endpoint = ENV.fetch("OPAL_GRAPHQL_URL", DEFAULT_ENDPOINT)

  def self.host = live? ? URI(endpoint).host : "sample"

  def self.live? = read_token.present?

  def self.assert_read_only!(query)
    String(query).scan(GQL_TOKENS).each do |token|
      raise ReadOnlyError, "Worlds proxy only allows read-only GraphQL queries." if FORBIDDEN_OPS.include?(token)
    end
  end

  def self.execute(query:, variables: {}, http_post: method(:post_json))
    assert_read_only!(query)
    token = read_token
    raise UnavailableError, "Sample mode: no OPAL_READ_TOKEN configured." if token.blank?

    http_post.call(endpoint, token, { query: query, variables: variables || {} })
  end

  def self.read_token
    return nil if ENV["OPAL_WORLDS_SAMPLE"] == "1"
    return ENV["OPAL_READ_TOKEN"].strip if ENV["OPAL_READ_TOKEN"].present?

    @read_token ||= fetch_vault_token
  end

  def self.reset_token_cache!
    @read_token = nil
  end

  def self.fetch_vault_token
    service_account = ENV["OP_SERVICE_ACCOUNT_TOKEN"]&.strip
    return nil if service_account.blank?

    stdout, status = capture_vault_item(service_account)
    extract_concealed_value(stdout) if status.success?
  rescue Errno::ENOENT, JSON::ParserError
    nil
  end
  private_class_method :fetch_vault_token

  def self.capture_vault_item(service_account)
    vault = ENV.fetch("OPAL_TUI_TOKEN_VAULT", "Agents")
    item = ENV.fetch("OPAL_TUI_TOKEN_ITEM", "OPAL_READ_TOKEN (opal /mcp read-only)")
    Open3.capture2(
      { "OP_SERVICE_ACCOUNT_TOKEN" => service_account },
      "op", "item", "get", item, "--vault", vault, "--format", "json", "--reveal"
    )
  end
  private_class_method :capture_vault_item

  def self.extract_concealed_value(json_text)
    fields = JSON.parse(json_text).fetch("fields", [])
    field = fields.find { |entry| entry["type"] == "CONCEALED" && entry["value"].present? }
    field&.dig("value")&.strip
  end
  private_class_method :extract_concealed_value

  def self.post_json(url, token, body)
    uri = URI(url)
    request = build_post(uri, token, body)
    opts = { use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 15 }
    response = Net::HTTP.start(uri.host, uri.port, **opts) { |http| http.request(request) }
    [ response.code.to_i, response.body ]
  end
  private_class_method :post_json

  def self.build_post(uri, token, body)
    request = Net::HTTP::Post.new(uri)
    request["Authorization"] = "Bearer #{token}"
    request["Content-Type"] = "application/json"
    request["Accept"] = "application/json"
    request.body = JSON.generate(body)
    request
  end
  private_class_method :build_post
end
