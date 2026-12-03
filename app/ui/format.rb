# How Obelisk writes numbers, as ui/src/format.ts does. A price keeps its market's decimals; a change
# has a sign and a typographic minus (U+2212), as the Figma file draws it.
module Format
  MINUS = "−".freeze

  module_function

  # 97412.5 → "97,412.50". Rounds the number's shortest decimal half away from zero, as the browser's
  # toLocaleString does.
  def price(value, decimals = 2)
    text = grouped(BigDecimal(value.abs.to_s).round(decimals, BigDecimal::ROUND_HALF_UP), decimals)
    value.negative? ? MINUS + text : text
  end

  # 0.4821 → "0.4821": a size in the base asset.
  def size(value, decimals = 4) = price(value, decimals)

  # 2.41 → "+2.41%", −3.12 → "−3.12%".
  def percent(value, decimals = 2)
    text = "#{fixed(value.abs, decimals)}%"
    return "+#{text}" if value.positive?
    return MINUS + text if value.negative?

    text
  end

  # 12.34 → "+12.3 bp", −4 → "−4.0 bp": an edge or a lean in basis points.
  def bps(value, decimals = 1)
    text = "#{fixed(value.abs, decimals)} bp"
    return "+#{text}" if value.positive?
    return MINUS + text if value.negative?

    text
  end

  # 25000 → "$25k", 5630 → "$5.6k", 950 → "$950": dollars, short.
  def dollars(value)
    return "$#{fixed(value, 0)}" if value < 1000

    "$#{fixed(value / 1000.0, 1).delete_suffix(".0")}k"
  end

  # 4 → "4s", 72 → "1m 12s", 3720 → "62m": how long something lasted.
  def lasted(seconds)
    whole = (seconds + 0.5).floor
    return "#{whole}s" if whole < 60
    return "#{whole / 60}m #{whole % 60}s" if whole < 600

    "#{(whole / 60.0 + 0.5).floor}m"
  end

  # Whether a change reads as up or down; zero reads as up.
  def direction(value) = value.negative? ? "down" : "up"

  # JavaScript's toFixed: the number's exact value rounded half away from zero, "-" for a negative.
  def fixed(value, decimals)
    scaled = (value.to_r.abs * (10**decimals)).round(half: :up)
    whole, part = scaled.divmod(10**decimals)
    text = decimals.zero? ? whole.to_s : "#{whole}.#{part.to_s.rjust(decimals, "0")}"
    value.negative? ? "-#{text}" : text
  end

  def grouped(decimal, decimals)
    whole, part = decimal.to_s("F").split(".")
    whole = whole.reverse.scan(/\d{1,3}/).join(",").reverse
    decimals.zero? ? whole : "#{whole}.#{(part || "").ljust(decimals, "0")[0, decimals]}"
  end
end
