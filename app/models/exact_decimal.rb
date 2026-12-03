# A decimal kept as its text and read back as BigDecimal (Fill, Transfer). Rails' own decimal type hands
# the database a float when it binds a BigDecimal, which drops digits past the 16th; this hands it the
# digits, so 0.123456789012345678 BTC comes back as itself on SQLite and PostgreSQL alike.
class ExactDecimal < ActiveModel::Type::Decimal
  def serialize(value) = cast(value)&.to_s("F")
end
