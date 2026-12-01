require "test_helper"

class OrderBookTest < ActiveSupport::TestCase
  KEY = %w[kraken BTC/USD].freeze

  def change(snapshot: false, bids: [], asks: [], at: Time.current)
    BookChange.new(key: KEY, at: at, snapshot: snapshot, bids: bids, asks: asks)
  end

  test "a snapshot replaces the book and sides read best first" do
    book = OrderBook.new.apply(change(bids: [ [ 1.0, 1.0 ] ]))
    book.apply(change(snapshot: true, bids: [ [ 99.0, 1.0 ], [ 100.0, 2.0 ] ],
                      asks: [ [ 102.0, 1.0 ], [ 101.0, 3.0 ] ]))

    assert_equal [ [ 100.0, 2.0 ], [ 99.0, 1.0 ] ], book.bids
    assert_equal [ [ 101.0, 3.0 ], [ 102.0, 1.0 ] ], book.asks
    assert_equal [ 100.0, 2.0 ], book.best_bid
    assert_equal [ 101.0, 3.0 ], book.best_ask
  end

  test "an update sets the levels it names and a size of 0 removes one" do
    book = OrderBook.new.apply(change(snapshot: true, bids: [ [ 100.0, 2.0 ], [ 99.0, 1.0 ] ]))
    book.apply(change(bids: [ [ 100.0, 0.0 ], [ 99.0, 5.0 ], [ 98.0, 1.0 ] ]))

    assert_equal [ [ 99.0, 5.0 ], [ 98.0, 1.0 ] ], book.bids
  end

  test "a book with a depth keeps only that many levels a side" do
    book = OrderBook.new(depth: 2).apply(change(snapshot: true, bids: [ [ 100.0, 1.0 ], [ 99.0, 1.0 ] ],
                                                asks: [ [ 101.0, 1.0 ], [ 102.0, 1.0 ] ]))
    book.apply(change(bids: [ [ 100.5, 1.0 ] ], asks: [ [ 100.8, 1.0 ] ]))

    assert_equal [ 100.5, 100.0 ], book.bids.map(&:first)
    assert_equal [ 100.8, 101.0 ], book.asks.map(&:first)
  end

  test "reads a given number of levels" do
    book = OrderBook.new.apply(change(snapshot: true, asks: [ [ 101.0, 1.0 ], [ 102.0, 1.0 ], [ 103.0, 1.0 ] ]))

    assert_equal [ [ 101.0, 1.0 ], [ 102.0, 1.0 ] ], book.asks(2)
  end
end
