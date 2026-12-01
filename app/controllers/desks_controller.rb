# GET /: the Desk, drawn from what the feeds saved and what the person chose (Desk, Desk::State). The
# page asks for itself again every second (refresh_controller.js) and morphs what changed; when the
# feeds saved nothing new, the ETag answers 304.
class DesksController < ApplicationController
  def show
    @desk = Desk.new(request.query_parameters)
    fresh_when etag: [ @desk.version, request.query_string ]
  end
end
