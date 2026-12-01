# A change to one market's order book, in one shape whichever exchange sent it. A snapshot replaces
# the book; an update sets each level it names, and a size of 0 takes the level away. Levels are
# [price, size] pairs of Floats.
BookChange = Data.define(:key, :at, :snapshot, :bids, :asks) do
  def snapshot? = snapshot
end
