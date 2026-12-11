require "test_helper"

class WorldsControllerTest < ActionDispatch::IntegrationTest
  test "serves launcher, world list, config, shared modules, and all six worlds" do
    get worlds_path
    assert_response :success
    assert_includes response.body, "OBELISK · WORLDS"

    get "/worlds/list.json"
    assert_response :success
    ids = response.parsed_body.map { |w| w["id"] }
    assert_equal %w[airport lens receipt simcity stillness subway], ids

    get "/worlds/config.json"
    assert_response :success
    assert_includes response.parsed_body.keys, "live"

    %w[opal.js field.js queries.js].each do |file|
      get "/worlds/shared/#{file}"
      assert_response :success
    end

    %w[stillness receipt lens simcity airport subway].each do |id|
      get world_path(id)
      assert_response :success
    end
  end

  test "returns 404 for unknown worlds and shared files" do
    get world_path("missing")
    assert_response :not_found

    get "/worlds/shared/nope.js"
    assert_response :not_found
  end

  test "rejects GraphQL mutations on /worlds/graphql" do
    post "/worlds/graphql", params: { query: "mutation { doSomething }" }, as: :json
    assert_response :bad_request
    assert_includes response.parsed_body["errors"].first["message"], "read-only"
  end

  test "desk page includes subtle link to Worlds" do
    get root_path
    assert_response :success
    assert_includes response.body, worlds_path
  end
end
