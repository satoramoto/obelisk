// Updating the app (docs/desktop.md, "Updates").
//
// Only a released build checks: the release workflow adds the updater's settings (where to look, and
// the public key a new version must be signed with) when it builds. A build from a pull request or a
// checkout has none, and never asks the network.
//
// The check runs at launch, while the splash shows and before Rails starts, so a new version replaces
// the bundle while nothing is reading from it. Then the app restarts into it. Offline, or when the
// release site does not answer, the app starts as it is.

use std::time::Duration;

use tauri::{AppHandle, Config};
use tauri_plugin_updater::UpdaterExt;

/// How long asking whether there is a newer version may take before the app starts without one.
const CHECK_TIMEOUT: Duration = Duration::from_secs(10);
/// How long downloading a new version (the whole app, Ruby and Rails included) may take.
const DOWNLOAD_TIMEOUT: Duration = Duration::from_secs(600);

/// Whether this build was given the updater's settings (tauri.conf.json's `plugins.updater`).
pub fn configured(config: &Config) -> bool {
    config.plugins.0.contains_key("updater")
}

/// Downloads and installs a newer version, if the release site has one, and returns its number.
/// `say` puts a line on the splash page. The caller restarts the app.
pub fn install_newer(
    handle: &AppHandle,
    say: impl Fn(&str),
) -> tauri_plugin_updater::Result<Option<String>> {
    tauri::async_runtime::block_on(async {
        let updater = handle.updater_builder().timeout(CHECK_TIMEOUT).build()?;
        let Some(mut update) = updater.check().await? else {
            return Ok(None);
        };
        say(&format!("Updating Obelisk to {}…", update.version));
        update.timeout = Some(DOWNLOAD_TIMEOUT);
        update.download_and_install(|_, _| {}, || {}).await?;
        Ok(Some(update.version))
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn config(json: &str) -> Config {
        serde_json::from_str(json).expect("a Tauri config")
    }

    #[test]
    fn a_build_without_updater_settings_does_not_check() {
        assert!(!configured(&config(
            r#"{"identifier": "com.satoramoto.obelisk"}"#
        )));
    }

    #[test]
    fn a_released_build_checks() {
        assert!(configured(&config(
            r#"{"identifier": "com.satoramoto.obelisk",
                "plugins": {"updater": {"pubkey": "key", "endpoints": []}}}"#
        )));
    }

    #[test]
    fn the_checked_in_config_has_no_updater_settings() {
        // The release workflow adds them; tauri.conf.json must not, or every pull request build
        // would ask the release site for updates.
        let checked_in = include_str!("../tauri.conf.json");
        assert!(!configured(&config(checked_in)));
    }
}
