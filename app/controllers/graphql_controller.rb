# POST /graphql: the query API (Graph::Schema). It only reads, so it takes no CSRF token.
class GraphqlController < ApplicationController
  skip_forgery_protection

  def execute
    result = Graph::Schema.execute(params[:query], variables: variables, operation_name: params[:operationName])
    render json: result
  end

  private

  def variables
    case (raw = params[:variables])
    when String then raw.present? ? JSON.parse(raw) : {}
    when ActionController::Parameters then raw.to_unsafe_h
    else {}
    end
  end
end
