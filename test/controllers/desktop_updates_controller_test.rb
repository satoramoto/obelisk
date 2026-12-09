require "test_helper"

class DesktopUpdatesControllerTest < ActionDispatch::IntegrationTest
  test "POST /desktop_update writes a check command and returns no content" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, DesktopUpdate::STATUS_FILE),
                 JSON.generate(state: "idle", current: "0.2.12"))
      previous = ENV.fetch("OBELISK_HOME", nil)
      ENV["OBELISK_HOME"] = dir
      begin
        post "/desktop_update"
        assert_response :no_content
        assert_equal({ "action" => "check" }, JSON.parse(File.read(File.join(dir, DesktopUpdate::COMMAND_FILE))))
      ensure
        ENV["OBELISK_HOME"] = previous
      end
    end
  end
end
