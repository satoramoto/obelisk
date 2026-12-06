require "test_helper"
require "open3"
require "tmpdir"

class PublishTest < ActiveSupport::TestCase
  setup do
    @dir = Dir.mktmpdir("obelisk publish ")
    @out = File.join(@dir, "signed files")
    FileUtils.mkdir_p(@out)
    %w[Obelisk_0.2.4_aarch64.dmg Obelisk_0.2.4_aarch64.app.tar.gz
       Obelisk_0.2.4_aarch64.app.tar.gz.sig latest.json].each { |name| File.write(File.join(@out, name), "signed") }
    commands
  end

  teardown { FileUtils.remove_entry(@dir) }

  test "publishes all four assets with the original destination and commit" do
    output, error, status = publish([ {} ])

    assert_predicate status, :success?, error
    assert_equal "published\n", output
    assert_empty rests
    assert_equal [ "release", "create", "desktop-v0.2.4", "--repo", "example/obelisk", "--target", "a" * 40,
                   "--title", "Obelisk 0.2.4", "--notes", "Obelisk 0.2.4, built from #{"a" * 40}.", "--latest",
                   *Dir.children(@out).sort.map { |name| File.join(@out, name) } ].sort, calls.sole.sort
  end

  test "retries GitHub server errors with bounded exponential delays" do
    _, error, status = publish([ failure("HTTP 500 (https://api.github.com/repos/example/obelisk/releases)"),
                                 failure("HTTP 502: Bad Gateway"), failure("HTTP 503: Service Unavailable"), {} ])

    assert_predicate status, :success?, error
    assert_equal %w[2 4 8], rests
    assert_equal 4, calls.size
    assert_equal 1, calls.uniq.size
  end

  test "stops after four failed attempts and preserves the failure status and diagnostics" do
    _, error, status = publish(Array.new(4) { failure("HTTP 504: Gateway Timeout", status: 17) })

    assert_equal 17, status.exitstatus
    assert_equal 4, calls.size
    assert_equal %w[2 4 8], rests
    assert_includes error, "HTTP 504: Gateway Timeout"
  end

  test "does not retry permissions validation existing releases or errors without an HTTP 5xx" do
    [ "HTTP 401: Bad credentials", "HTTP 403: Forbidden", "HTTP 422: Validation Failed",
      "a release with the same tag name already exists: desktop-v0.2.4",
      "connection reset", "HTTP 5000" ].each do |error|
      _, _, status = publish([ failure(error) ])

      assert_equal 1, status.exitstatus, error
      assert_equal 1, calls.size, error
      assert_empty rests, error
    end
  end

  test "stops when a partial draft could not be cleaned up" do
    _, _, status = publish([ failure("HTTP 500\ncleaning up draft failed: HTTP 503") ])

    assert_equal 1, status.exitstatus
    assert_equal 1, calls.size
    assert_empty rests
  end

  test "a permanent failure after a server error stops further retries" do
    _, _, status = publish([ failure("HTTP 500"), failure("HTTP 403: Forbidden") ])

    assert_equal 1, status.exitstatus
    assert_equal 2, calls.size
    assert_equal [ "2" ], rests
  end

  private

  def failure(error, status: 1) = { stderr: error, status: status }
  def calls = JSON.parse(File.read(File.join(@dir, "calls.json")))
  def rests = File.read(File.join(@dir, "rests")).lines.map(&:strip)

  def publish(responses)
    File.write(File.join(@dir, "responses.json"), responses.to_json)
    File.write(File.join(@dir, "calls.json"), "[]")
    File.write(File.join(@dir, "rests"), "")
    env = { "PATH" => "#{@dir}:#{ENV.fetch("PATH")}", "PUBLISH_TEST_DIR" => @dir,
            "OBELISK_RELEASES_REPO" => "example/obelisk", "GH_TOKEN" => "test" }
    Open3.capture3(env, "/bin/bash", Rails.root.join(".github/release/publish.sh").to_s, @out, "0.2.4", "a" * 40)
  end

  def command(name, source)
    path = File.join(@dir, name)
    File.write(path, "#!#{RbConfig.ruby}\n#{source}")
    File.chmod(0o755, path)
  end

  def commands
    command("gh", <<~'RUBY')
      require "json"
      dir = ENV.fetch("PUBLISH_TEST_DIR")
      path = File.join(dir, "calls.json")
      calls = JSON.parse(File.read(path)) << ARGV
      File.write(path, calls.to_json)
      response = JSON.parse(File.read(File.join(dir, "responses.json"))).fetch(calls.size - 1)
      $stdout.write(response.fetch("stdout", response.fetch("status", 0).zero? ? "published\n" : ""))
      $stderr.write(response.fetch("stderr", ""))
      exit response.fetch("status", 0)
    RUBY
    command("sleep", 'File.open(File.join(ENV.fetch("PUBLISH_TEST_DIR"), "rests"), "a") { |file| file.puts(ARGV) }')
  end
end
