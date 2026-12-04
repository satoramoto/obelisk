# The desktop app (docs/desktop.md): production's settings, on this Mac, for one person.
#
# The Tauri shell starts this Rails as a child process on 127.0.0.1 and points its window at it. It sets
# OBELISK_HOME to the app's own folder (~/Library/Application Support/com.satoramoto.obelisk), where the
# databases live, because the app bundle itself is read-only.
require_relative "production"

Rails.application.configure do
  # Plain HTTP on loopback: nothing leaves the machine, and there is no certificate to present.
  config.assume_ssl = false
  config.force_ssl = false

  # Only loopback names, so a web page that rebinds its own name to 127.0.0.1 cannot reach this server
  # (DNS rebinding). The port is the one the shell picks; host checks ignore it.
  config.hosts = [ "127.0.0.1", "localhost" ]

  # The shell keeps the log beside the databases; stdout is where it reads it from.
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
end
