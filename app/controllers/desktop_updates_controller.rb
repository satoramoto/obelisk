# Triggers a desktop update check or restarts into a downloaded update (DesktopUpdate).
class DesktopUpdatesController < ApplicationController
  def create
    DesktopUpdate.current&.trigger!
    head :no_content
  end
end
