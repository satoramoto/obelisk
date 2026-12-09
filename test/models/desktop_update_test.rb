require "test_helper"

class DesktopUpdateTest < ActiveSupport::TestCase
  test "returns nil when OBELISK_HOME is unset or has no status file" do
    assert_nil DesktopUpdate.current(home: nil)
    assert_nil DesktopUpdate.version(home: nil)

    Dir.mktmpdir do |dir|
      assert_nil DesktopUpdate.current(home: dir)
      assert_nil DesktopUpdate.version(home: dir)
    end
  end

  test "reads status, writes check or restart commands atomically, and renders the button" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, DesktopUpdate::STATUS_FILE),
                 JSON.generate(state: "up_to_date", current: "0.2.12", version: nil, message: nil))

      update = DesktopUpdate.current(home: dir)
      assert_equal "up_to_date", update.state
      assert_not update.ready?
      assert_not update.busy?
      assert_includes update.title, "0.2.12"
      assert_operator DesktopUpdate.version(home: dir), :>, 0

      assert_equal "check", update.trigger!
      assert_equal({ "action" => "check" }, JSON.parse(File.read(File.join(dir, DesktopUpdate::COMMAND_FILE))))

      idle_html = Widgets::UpdateButton.html(state: update.state, title: update.title,
                                             badge: update.badge, busy: update.busy?)
      assert_includes idle_html, "ob-update-button"
      assert_includes idle_html, 'data-state="up_to_date"'

      File.write(File.join(dir, DesktopUpdate::STATUS_FILE),
                 JSON.generate(state: "ready", current: "0.2.12", version: "0.2.13", message: nil))
      ready = DesktopUpdate.current(home: dir)
      assert ready.ready?
      assert_equal "v0.2.13", ready.badge
      assert_equal "restart", ready.trigger!
      assert_equal({ "action" => "restart" }, JSON.parse(File.read(File.join(dir, DesktopUpdate::COMMAND_FILE))))

      ready_html = Widgets::UpdateButton.html(state: ready.state, title: ready.title,
                                              badge: ready.badge, busy: ready.busy?)
      assert_includes ready_html, 'data-state="ready"'
      assert_includes ready_html, "v0.2.13"
    end
  end
end
