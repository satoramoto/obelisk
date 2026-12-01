# The time a feed reads and the waiting it does, as one object, so a test can stand in for both.
# Under the reactor, `sleep` yields the fiber.
class Feed::Clock
  def now = Time.current
  def rest(seconds) = sleep(seconds)
end
