// Updating the app (docs/desktop.md, "Updates").
//
// Only a released build checks: the release workflow adds the updater's settings (where to look, and
// the public key a new version must be signed with) when it builds. A build from a pull request or a
// checkout has none, and never asks the network.
//
// A download never holds up the Desk. At launch the app asks whether there is a newer version (ten
// seconds at most). If the new version is already downloaded, in the app's own folder, it is checked
// against its signature and swapped in before Rails starts, while nothing reads from the bundle, and
// the app restarts into it: seconds, from the disk. If not, Rails starts at once and the download runs
// behind it, for the next launch. A bundle that cannot be replaced (opened from the .dmg, translocated
// by Gatekeeper, in a folder this user cannot write to) is never updated, so it never downloads.

use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::thread;
use std::time::Duration;

use tauri::{AppHandle, Config, Manager};
use tauri_plugin_updater::{Update, UpdaterExt};

/// How long asking whether there is a newer version may take before the app starts without one.
const CHECK_TIMEOUT: Duration = Duration::from_secs(10);
/// How long downloading a new version (the whole app, Ruby and Rails included) may take. It runs
/// behind the Desk, so this bounds only how long a stalled download is kept trying.
const DOWNLOAD_TIMEOUT: Duration = Duration::from_secs(1800);

/// Whether this build was given the updater's settings (tauri.conf.json's `plugins.updater`).
pub fn configured(config: &Config) -> bool {
    config.plugins.0.contains_key("updater")
}

/// What the launch should do about updates.
pub enum Outcome {
    /// A newer version was installed: restart into it.
    Installed,
    /// Start Rails. A newer version may be downloading behind it.
    Start,
}

/// Installs a newer version already downloaded, or starts downloading one for the next launch.
/// `say` puts a line on the splash page.
pub fn at_launch(handle: &AppHandle, say: impl Fn(&str)) -> Outcome {
    match bundle() {
        Some(bundle) if replaceable(&bundle) => {}
        _ => return Outcome::Start,
    }
    let Ok(home) = handle.path().app_data_dir() else {
        return Outcome::Start;
    };
    let downloads = home.join("updates");
    let update = match tauri::async_runtime::block_on(check(handle)) {
        Ok(Some(update)) => update,
        Ok(None) => {
            let _ = fs::remove_dir_all(&downloads);
            return Outcome::Start;
        }
        Err(error) => {
            eprintln!("Obelisk could not check for updates: {error}");
            return Outcome::Start;
        }
    };

    let archive = archive_path(&downloads, &update.version);
    if let Ok(bytes) = fs::read(&archive) {
        say(&format!("Updating Obelisk to {}…", update.version));
        // install() checks the bytes against this update's signature before it touches the bundle.
        let installed = update.install(&bytes);
        let _ = fs::remove_dir_all(&downloads);
        match installed {
            Ok(()) => return Outcome::Installed,
            Err(error) => eprintln!("Obelisk could not install {}: {error}", update.version),
        }
        say("Starting Obelisk…");
        return Outcome::Start;
    }

    thread::spawn(move || {
        if let Err(error) = download(update, &downloads) {
            eprintln!("Obelisk could not download an update: {error}");
        }
    });
    Outcome::Start
}

async fn check(handle: &AppHandle) -> tauri_plugin_updater::Result<Option<Update>> {
    handle
        .updater_builder()
        .timeout(CHECK_TIMEOUT)
        .build()?
        .check()
        .await
}

/// Downloads the update's archive (download() checks its signature) and keeps it for the next launch,
/// in place of any other version's. Written whole to a temporary name and renamed, so a launch never
/// reads half a file.
fn download(mut update: Update, downloads: &Path) -> Result<(), Box<dyn std::error::Error>> {
    update.timeout = Some(DOWNLOAD_TIMEOUT);
    let bytes = tauri::async_runtime::block_on(update.download(|_, _| {}, || {}))?;
    let _ = fs::remove_dir_all(downloads);
    fs::create_dir_all(downloads)?;
    let archive = archive_path(downloads, &update.version);
    let partial = archive.with_extension("part");
    fs::write(&partial, bytes)?;
    fs::rename(&partial, &archive)?;
    Ok(())
}

fn archive_path(downloads: &Path, version: &str) -> PathBuf {
    downloads.join(format!("Obelisk_{version}.app.tar.gz"))
}

/// The running app's bundle: Obelisk.app, three levels above Contents/MacOS/obelisk-desktop.
fn bundle() -> Option<PathBuf> {
    let executable = std::env::current_exe().ok()?;
    let bundle = executable.ancestors().nth(3)?;
    (bundle.extension()? == "app").then(|| bundle.to_path_buf())
}

/// Whether the updater can swap the bundle without asking for an administrator's password: it
/// renames the bundle within its folder, so that folder must be writable by this user, on a volume
/// mounted read-write (a mounted .dmg is not). A copy Gatekeeper translocated runs from a read-only
/// mount under AppTranslocation, and replacing it would not replace the app the user opened.
pub fn replaceable(bundle: &Path) -> bool {
    if bundle
        .components()
        .any(|part| part.as_os_str() == "AppTranslocation")
    {
        return false;
    }
    let Some(folder) = bundle.parent() else {
        return false;
    };
    writable(folder).unwrap_or(false)
}

fn writable(folder: &Path) -> io::Result<bool> {
    use std::ffi::CString;
    use std::os::unix::ffi::OsStrExt;
    let path = CString::new(folder.as_os_str().as_bytes()).map_err(io::Error::other)?;
    // SAFETY: access(2) reads a NUL-terminated path and changes nothing. It answers for the real
    // user, and with EROFS on a read-only volume.
    Ok(unsafe { libc::access(path.as_ptr(), libc::W_OK) } == 0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::PermissionsExt;

    fn config(json: &str) -> Config {
        serde_json::from_str(json).expect("a Tauri config")
    }

    fn folder(name: &str) -> PathBuf {
        let folder =
            std::env::temp_dir().join(format!("obelisk-update-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&folder);
        fs::create_dir_all(folder.join("Obelisk.app")).unwrap();
        folder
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

    #[test]
    fn a_bundle_in_a_writable_folder_is_replaceable() {
        let folder = folder("writable");
        assert!(replaceable(&folder.join("Obelisk.app")));
        fs::remove_dir_all(folder).unwrap();
    }

    #[test]
    fn a_bundle_in_a_folder_this_user_cannot_write_is_not() {
        let folder = folder("locked");
        fs::set_permissions(&folder, fs::Permissions::from_mode(0o555)).unwrap();
        assert!(!replaceable(&folder.join("Obelisk.app")));
        fs::set_permissions(&folder, fs::Permissions::from_mode(0o755)).unwrap();
        fs::remove_dir_all(folder).unwrap();
    }

    #[test]
    fn a_translocated_bundle_is_not() {
        let translocated =
            Path::new("/private/var/folders/xy/T/AppTranslocation/0A1B2C3D/d/Obelisk.app");
        assert!(!replaceable(translocated));
    }

    #[test]
    fn a_downloaded_archive_is_named_for_its_version() {
        let downloads = Path::new("/home/updates");
        assert_eq!(
            archive_path(downloads, "0.2.0"),
            Path::new("/home/updates/Obelisk_0.2.0.app.tar.gz")
        );
        assert_eq!(
            archive_path(downloads, "0.2.0").with_extension("part"),
            Path::new("/home/updates/Obelisk_0.2.0.app.tar.part")
        );
    }
}
