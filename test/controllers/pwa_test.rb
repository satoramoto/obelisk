require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "the manifest makes the Desk installable, in the Desk's colours, with icons that exist" do
    get pwa_manifest_path(format: :json)

    assert_response :ok
    manifest = response.parsed_body

    assert_equal [ "Obelisk", "/", "standalone", "#08090b" ],
                 manifest.values_at("name", "start_url", "display", "background_color")
    manifest["icons"].each { |icon| assert_path_exists Rails.public_path.join(icon["src"].delete_prefix("/")) }
    assert_includes manifest["icons"].pluck("sizes"), "192x192"
    assert_includes manifest["icons"].pluck("purpose"), "maskable"
  end

  test "the service worker keeps only the shell, never the Desk or the query API" do
    get pwa_service_worker_path(format: :js)

    assert_response :ok
    assert_includes response.body, %(event.respondWith(fetch(request).catch(() => caches.match("/offline.html"))))
    assert_equal 1, response.body.scan("|| fetchAndKeep(request)").size, "only fingerprinted assets are stored"
    assert_includes response.body, %(url.pathname.startsWith("/assets/"))
  end

  test "every page links the manifest" do
    get root_path,
        headers: { "User-Agent" => "Mozilla/5.0 (Macintosh) AppleWebKit/605.1.15 Version/26.0 Safari/605.1.15" }

    assert_select "link[rel=manifest][href=?]", "/manifest.json"
    assert_select "meta[name=theme-color][content=?]", "#08090b"
  end
end
