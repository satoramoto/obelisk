# One trade on an exchange's tape, in one shape whichever exchange sent it. `side` is "buy" or "sell"
# as the exchange reports it (docs/feeds.md says whose side each one means).
Print = Data.define(:key, :at, :price, :size, :side, :trade_id)
