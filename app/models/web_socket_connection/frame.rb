# One WebSocket frame (RFC 6455, section 5.2). A client masks what it sends; a server must not mask
# what it sends, so a masked frame read here is unmasked all the same.
class WebSocketConnection::Frame
  OPCODES = { continuation: 0x0, text: 0x1, binary: 0x2, close: 0x8, ping: 0x9, pong: 0xA }.freeze
  NAMES = OPCODES.invert.freeze
  # The largest frame read: an exchange's book snapshot is well under this.
  MAX_PAYLOAD = 16 * 1024 * 1024

  attr_reader :opcode, :payload, :fin

  def initialize(opcode:, payload: "", fin: true)
    @opcode = opcode
    @payload = payload.b
    @fin = fin
  end

  def self.read(io)
    first, second = exactly(io, 2).bytes
    opcode = NAMES.fetch(first & 0x0F) { raise WebSocketConnection::Error, "unknown opcode #{first & 0x0F}" }
    new(opcode: opcode, payload: payload(io, second), fin: first.anybits?(0x80))
  end

  def self.payload(io, second)
    length = payload_length(io, second & 0x7F)
    raise WebSocketConnection::Error, "frame of #{length} bytes is too large" if length > MAX_PAYLOAD

    mask = second.anybits?(0x80) ? exactly(io, 4) : nil
    payload = exactly(io, length)
    mask ? unmask(payload, mask) : payload
  end

  def self.payload_length(io, length)
    case length
    when 126 then exactly(io, 2).unpack1("n")
    when 127 then exactly(io, 8).unpack1("Q>")
    else length
    end
  end

  def self.exactly(io, count)
    return "".b if count.zero?

    data = io.read(count)
    raise WebSocketConnection::Closed, "connection ended" if data.nil? || data.bytesize < count

    data.b
  end

  def self.unmask(payload, mask)
    keys = mask.bytes
    payload.bytes.each_with_index.map { |byte, i| byte ^ keys[i % 4] }.pack("C*")
  end

  def control? = OPCODES.fetch(opcode) >= 0x8

  # The frame as a client sends it: masked with a fresh key.
  def encode(mask: SecureRandom.random_bytes(4))
    header = [ (fin ? 0x80 : 0) | OPCODES.fetch(opcode) ].pack("C") + length_bytes
    header + mask + self.class.unmask(payload, mask)
  end

  private

  def length_bytes
    size = payload.bytesize
    if size < 126 then [ 0x80 | size ].pack("C")
    elsif size < 65_536 then [ 0x80 | 126, size ].pack("Cn")
    else [ 0x80 | 127, size ].pack("CQ>")
    end
  end
end
