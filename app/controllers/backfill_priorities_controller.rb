# Queue order is a local preference, like the watchlist. It never initiates a trade.
class BackfillPrioritiesController < ApplicationController
  def create
    BackfillRun.find(params.require(:run_id)).prioritize!(pair: params[:pair], market: params[:market])
    head :no_content
  end
end
