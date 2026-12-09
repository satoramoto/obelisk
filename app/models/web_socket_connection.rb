require "socket"
require "openssl"
require "securerandom"
require "digest/sha1"

# A WebSocket client (RFC 6455), on the standard library's sockets: under the feeds process's reactor,
# a read or a write that has to wait yields the fiber, as Net::HTTP does in opal's Vast processes. It
# is ours rather than a gem's (AGENTS.md, "Dependencies"): text frames, fragmented messages, ping,
# pong and close, which is all an exchange's market data feed uses. No extensions are asked for, so
# frames never arrive compressed.
class WebSocketConnection
  GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11".freeze

  class Error < StandardError; end
  class Closed < Error; end

  # Connects to a ws:// or wss:// URL and completes the opening handshake.
  def self.connect(url, connect_timeout: 10, headers: {})
    uri = URI.parse(url)
    tls = uri.scheme == "wss"
    port = uri.port || (tls ? 443 : 80)
    socket = Socket.tcp(uri.host, port, connect_timeout: connect_timeout)
    socket = secure(socket, uri.host) if tls
    new(socket).tap { |web_socket| web_socket.handshake(uri, headers: headers) }
  rescue StandardError
    socket&.close
    raise
  end

  def self.secure(socket, host)
    context = OpenSSL::SSL::SSLContext.new
    context.set_params(verify_mode: OpenSSL::SSL::VERIFY_PEER)
    tls = OpenSSL::SSL::SSLSocket.new(socket, context)
    tls.hostname = host
    tls.sync_close = true
    tls.connect
    tls.post_connection_check(host)
    tls
  end

  def initialize(io)
    @io = io
    @closed = false
  end

  def handshake(uri, headers: {})
    key = [ SecureRandom.random_bytes(16) ].pack("m0")
    @io.write(request(uri, key, headers: headers))
    status = @io.gets("\r\n").to_s
    response_headers = read_headers
    raise Error, "handshake refused: #{status.strip}" unless status.start_with?("HTTP/1.1 101")
    unless response_headers["sec-websocket-accept"] == self.class.accept(key)
      raise Error, "handshake answered the wrong key"
    end

    self
  end

  def self.accept(key) = [ Digest::SHA1.digest(key + GUID) ].pack("m0")

  def write_text(text) = write(Frame.new(opcode: :text, payload: text))

  # The next message's text. Answers a ping with a pong on the way; raises Closed when the other end
  # closes the connection.
  def read
    message = nil
    loop do
      frame = Frame.read(@io)
      message = take(frame, message)
      return message.force_encoding(Encoding::UTF_8) if message && frame.fin && !frame.control?
    end
  end

  def close
    return if @closed

    @closed = true
    write(Frame.new(opcode: :close, payload: [ 1000 ].pack("n")))
  rescue IOError, SystemCallError, OpenSSL::SSL::SSLError
    nil
  ensure
    @io.close unless @io.closed?
  end

  private

  def request(uri, key, headers: {})
    path = uri.request_uri
    extra = headers.map { |name, value| "#{name}: #{value}" }
    [ "GET #{path} HTTP/1.1", "Host: #{uri.host}", "Upgrade: websocket", "Connection: Upgrade",
      "Sec-WebSocket-Key: #{key}", "Sec-WebSocket-Version: 13", *extra, "", "" ].join("\r\n")
  end

  def read_headers
    headers = {}
    while (line = @io.gets("\r\n")) && line != "\r\n"
      name, value = line.split(":", 2)
      headers[name.strip.downcase] = value.to_s.strip
    end
    headers
  end

  # What a frame does to the message being read: data starts or adds to it, control frames are
  # answered and leave it as it was.
  def take(frame, message)
    case frame.opcode
    when :ping then write(Frame.new(opcode: :pong, payload: frame.payload))
    when :close then closed_by_peer(frame)
    when :continuation then return message << frame.payload
    when :text, :binary then return frame.payload.dup
    end
    message
  end

  def write(frame)
    @io.write(frame.encode)
  end

  def closed_by_peer(frame)
    code = frame.payload.bytesize >= 2 ? frame.payload.unpack1("n") : nil
    close
    raise Closed, "closed by the server#{" (#{code})" if code}"
  end
end
