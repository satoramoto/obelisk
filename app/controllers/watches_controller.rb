# The pair browser's Watch toggle: POST /watches?pair=BTC-USD watches a pair, DELETE /watches/BTC-USD
# stops. The feeds notice within Feeds::WATCH seconds and subscribe or unsubscribe without a restart.
# Obelisk runs for one person on their own machine, so who may write is not decided yet: these change
# only what is watched, never anything that trades.
class WatchesController < ApplicationController
  PAIR = /\A([A-Z0-9.]{1,20})-([A-Z0-9.]{1,20})\z/

  def create
    Watch.start!(*pair)
    head :no_content
  end

  def destroy
    Watch.stop!(*pair)
    head :no_content
  end

  private

  def pair
    params.require(:pair).to_s.upcase.match(PAIR)&.captures or raise ActionController::BadRequest, "pair is BASE-QUOTE"
  end
end
