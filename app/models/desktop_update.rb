# Status and one-click trigger for the desktop app's built-in updater (docs/desktop.md, "Updates").
# The Tauri shell writes `update-status.json` into OBELISK_HOME and watches `update-command.json`
# there, so the Desk can show an update icon button and trigger checks or restarts without any
# Tauri IPC permissions.
class DesktopUpdate
  STATUS_FILE = "update-status.json".freeze
  COMMAND_FILE = "update-command.json".freeze

  attr_reader :home, :state, :current, :version, :message, :mtime

  def self.current(home: ENV.fetch("OBELISK_HOME", nil))
    path = status_path(home)
    return unless path && File.file?(path)

    new(home: home, data: JSON.parse(File.read(path)), mtime: File.mtime(path).to_f)
  rescue JSON::ParserError, SystemCallError
    nil
  end

  def self.version(home: ENV.fetch("OBELISK_HOME", nil))
    path = status_path(home)
    return unless path && File.file?(path)

    File.mtime(path).to_f
  rescue SystemCallError
    nil
  end

  def self.status_path(home)
    home.blank? ? nil : File.join(home, STATUS_FILE)
  end
  private_class_method :status_path

  def initialize(home:, data:, mtime: nil)
    @home = home
    @state = data["state"].to_s
    @current = data["current"]
    @version = data["version"]
    @message = data["message"]
    @mtime = mtime
  end

  def ready? = state == "ready"
  def busy? = %w[checking downloading].include?(state)
  def badge = ready? && version ? "v#{version}" : nil
  def props = { state: state, title: title, badge: badge, busy: busy? }

  def title
    TITLES.fetch(state, TITLES["idle"]).call(self)
  end

  TITLES = {
    "checking" => ->(_) { "Checking for updates…" },
    "downloading" => ->(u) { "Downloading Obelisk v#{u.version}…" },
    "ready" => ->(u) { "Update ready: v#{u.version} — click to restart and install" },
    "up_to_date" => ->(u) { "Obelisk v#{u.current} is up to date — click to check again" },
    "unavailable" => ->(u) { u.message.presence || "Move Obelisk.app to Applications to update" },
    "error" => ->(u) { "Update check failed (#{u.message}) — click to retry" },
    "idle" => ->(u) { "Check for updates#{u.current ? " (v#{u.current})" : ""}" }
  }.freeze

  # Asks the desktop shell to either restart into the ready archive or check for a newer release.
  def trigger!
    action = ready? ? "restart" : "check"
    target = File.join(home, COMMAND_FILE)
    partial = "#{target}.part"
    File.write(partial, JSON.generate(action: action))
    File.rename(partial, target)
    action
  end
end
