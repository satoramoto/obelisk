require "test_helper"

# Against a stand-in server on the other end of a socket pair: the handshake, frames each way, and what
# the client does with pings, fragments and a close.
class WebSocketConnectionTest < ActiveSupport::TestCase
  Frame = WebSocketConnection::Frame

  setup do
    @client_io, @server_io = UNIXSocket.pair
  end

  teardown do
    [ @client_io, @server_io ].each { |io| io.close unless io.closed? }
  end

  # Reads the client's upgrade request and answers it; gives back the request's headers.
  def accept(answer_key: nil)
    lines = []
    while (line = @server_io.gets("\r\n")) != "\r\n"
      lines << line
    end
    headers = lines.drop(1).to_h { |header| header.split(": ", 2).map(&:strip) }
    key = answer_key || WebSocketConnection.accept(headers.fetch("Sec-WebSocket-Key"))
    @server_io.write("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n" \
                     "Sec-WebSocket-Accept: #{key}\r\n\r\n")
    [ lines.first, headers ]
  end

  # A frame as a server sends it: unmasked.
  def send_frame(opcode, payload, fin: true)
    length = payload.bytesize
    header = [ (fin ? 0x80 : 0) | Frame::OPCODES.fetch(opcode) ].pack("C")
    header += length < 126 ? [ length ].pack("C") : [ 126, length ].pack("Cn")
    @server_io.write(header + payload.b)
  end

  def connected
    server = Thread.new { accept }
    connection = WebSocketConnection.new(@client_io).handshake(URI("wss://feed.example/v2?x=1"))
    [ connection, server.value ]
  end

  test "asks to upgrade with a key and accepts the answer to it" do
    _, (request_line, headers) = connected

    assert_equal "GET /v2?x=1 HTTP/1.1\r\n", request_line
    assert_equal [ "feed.example", "websocket", "Upgrade", "13" ],
                 headers.values_at("Host", "Upgrade", "Connection", "Sec-WebSocket-Version")
    assert_equal 16, headers.fetch("Sec-WebSocket-Key").unpack1("m0").bytesize
  end

  test "refuses an answer to another key" do
    server = Thread.new { accept(answer_key: "wrong") }

    assert_raises(WebSocketConnection::Error) { WebSocketConnection.new(@client_io).handshake(URI("ws://feed.example/")) }
    server.join
  end

  test "sends text masked, and the server reads it back" do
    connection, = connected
    connection.write_text('{"method":"subscribe"}')

    frame = Frame.read(@server_io)
    assert_equal [ :text, '{"method":"subscribe"}', true ], [ frame.opcode, frame.payload, frame.fin ]
  end

  test "reads text, answers a ping with a pong, and joins a fragmented message" do
    connection, = connected
    send_frame(:ping, "are you there")
    send_frame(:text, '{"a":', fin: false)
    send_frame(:continuation, "1}")

    assert_equal '{"a":1}', connection.read
    pong = Frame.read(@server_io)
    assert_equal [ :pong, "are you there" ], [ pong.opcode, pong.payload ]
  end

  test "reads a message longer than 125 bytes" do
    connection, = connected
    send_frame(:text, "x" * 300)

    assert_equal "x" * 300, connection.read
  end

  test "a close from the server ends the connection" do
    connection, = connected
    send_frame(:close, [ 1001 ].pack("n"))

    error = assert_raises(WebSocketConnection::Closed) { connection.read }
    assert_match "1001", error.message
    assert_predicate @client_io, :closed?
  end

  test "a connection that ends mid-frame is closed" do
    connection, = connected
    @server_io.write("#{[ 0x81, 10 ].pack("CC")}abc")
    @server_io.close

    assert_raises(WebSocketConnection::Closed) { connection.read }
  end
end
