require "test_helper"

class DesksControllerTest < ActionDispatch::IntegrationTest
  test "the Desk is the root, and answers 304 while the feeds have saved nothing new" do
    get root_path,
        headers: { "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }

    assert_response :ok
    etag = response.headers["ETag"]
    get root_path,
        headers: { "If-None-Match" => etag,
                   "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }

    assert_response :not_modified
  end
end
