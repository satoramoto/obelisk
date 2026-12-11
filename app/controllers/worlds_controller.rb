# Serves Obelisk Worlds (/worlds): zero-dependency mini UIs completely separate from the Market Desk.
class WorldsController < ApplicationController
  skip_forgery_protection only: :graphql
  skip_after_action :verify_same_origin_request, only: :shared

  def index
    path = World.launcher_path
    return head :not_found unless path

    serve_static(path, "text/html; charset=utf-8")
  end

  def list
    render json: World.all.map(&:to_h)
  end

  def status
    render json: { live: OpalProxy.live?, host: OpalProxy.host }
  end

  def shared
    asset = World.shared_asset(params[:file])
    return head :not_found unless asset

    serve_static(asset.first, asset.last)
  end

  def show
    world = World.find(params[:id])
    return head :not_found unless world

    serve_static(world.html_path, "text/html; charset=utf-8")
  end

  def graphql
    status, body = OpalProxy.execute(query: params[:query], variables: query_variables)
    render plain: body, status: status, content_type: "application/json"
  rescue OpalProxy::ReadOnlyError => e
    render json: { errors: [ { message: e.message } ] }, status: :bad_request
  rescue OpalProxy::UnavailableError => e
    render json: { errors: [ { message: e.message } ] }, status: :service_unavailable
  end

  private

  def serve_static(path, content_type)
    response.headers["Cache-Control"] = "no-store"
    render plain: path.read(encoding: "UTF-8"), content_type: content_type
  end

  def query_variables
    case (raw = params[:variables])
    when String then raw.present? ? JSON.parse(raw) : {}
    when ActionController::Parameters then raw.to_unsafe_h
    else {}
    end
  end
end
