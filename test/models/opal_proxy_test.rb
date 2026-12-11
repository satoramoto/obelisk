require "test_helper"

class OpalProxyTest < ActiveSupport::TestCase
  test "assert_read_only! allows queries and ignores keywords inside strings and comments" do
    assert_nothing_raised do
      OpalProxy.assert_read_only!("# mutation in comment\nquery Home { readAt }")
      OpalProxy.assert_read_only!('query { search(q: "mutation subscription") }')
    end

    assert_raises(OpalProxy::ReadOnlyError) do
      OpalProxy.assert_read_only!("mutation { vastInstanceAct(instanceId: \"1\", action: REBOOT) { ok } }")
    end

    assert_raises(OpalProxy::ReadOnlyError) do
      OpalProxy.assert_read_only!("subscription { events { id } }")
    end
  end

  test "execute refuses writes and forwards read-only queries with bearer token" do
    captured = nil
    fake_post = lambda do |url, token, body|
      captured = { url: url, token: token, body: body }
      [ 200, '{"data":{"readAt":"2026-12-11T12:00:00Z"}}' ]
    end

    with_env("OPAL_READ_TOKEN" => "test-token", "OPAL_WORLDS_SAMPLE" => nil) do
      status, body = OpalProxy.execute(query: "query { readAt }", variables: { hours: 24 }, http_post: fake_post)
      assert_equal 200, status
      assert_includes body, "readAt"
      assert_equal "test-token", captured[:token]
      assert_equal({ query: "query { readAt }", variables: { hours: 24 } }, captured[:body])
    end
  end

  test "execute raises UnavailableError in sample mode" do
    with_env("OPAL_WORLDS_SAMPLE" => "1", "OPAL_READ_TOKEN" => nil) do
      assert_not OpalProxy.live?
      assert_equal "sample", OpalProxy.host
      assert_raises(OpalProxy::UnavailableError) do
        OpalProxy.execute(query: "query { readAt }")
      end
    end
  end

  private

  def with_env(overrides)
    previous = overrides.keys.index_with { |k| ENV.fetch(k, nil) }
    overrides.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
    OpalProxy.reset_token_cache!
    yield
  ensure
    previous.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
    OpalProxy.reset_token_cache!
  end
end
