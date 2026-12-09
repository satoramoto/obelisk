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
//
// While running, the Desk's update icon button (and the Obelisk → Check for Updates… menu item) can
// trigger a check or restart into a downloaded update without granting Tauri IPC permissions to the
// webview: the shell writes `update-status.json` and polls `update-command.json` in `OBELISK_HOME`.

use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread;
use std::time::Duration;

use tauri::{AppHandle, Config, Manager};
use tauri_plugin_updater::{Update, UpdaterExt};

use crate::rails::Children;

/// Menu item id for the native macOS "Check for Updates…" item.
pub const MENU_ID: &str = "check-for-updates";

/// How long asking whether there is a newer version may take before the app starts without one.
const CHECK_TIMEOUT: Duration = Duration::from_secs(10);
/// How long downloading a new version (the whole app, Ruby and Rails included) may take. It runs
/// behind the Desk, so this bounds only how long a stalled download is kept trying.
const DOWNLOAD_TIMEOUT: Duration = Duration::from_secs(1800);
/// How often the shell polls `update-command.json` for a click from the Desk's update button.
const COMMAND_POLL: Duration = Duration::from_millis(400);

const STATUS_FILE: &str = "update-status.json";
const COMMAND_FILE: &str = "update-command.json";

/// Shared state for manual and background update checks.
#[derive(Default)]
pub struct State {
    busy: AtomicBool,
    ready_version: Mutex<Option<String>>,
}

impl State {
    fn set_ready(&self, version: Option<String>) {
        *self.ready_version.lock().unwrap() = version;
    }

    fn ready(&self) -> Option<String> {
        self.ready_version.lock().unwrap().clone()
    }
}

struct BusyGuard<'a>(&'a AtomicBool);

impl Drop for BusyGuard<'_> {
    fn drop(&mut self) {
        self.0.store(false, Ordering::Release);
    }
}

#[derive(Debug, PartialEq, Eq)]
enum Command {
    Check,
    Restart,
}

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
    let Ok(home) = handle.path().app_data_dir() else {
        return Outcome::Start;
    };
    let current = current_version(handle);
    match bundle() {
        Some(bundle) if replaceable(&bundle) => {}
        _ => {
            let _ = write_status(
                &home,
                "unavailable",
                &current,
                None,
                Some("Move Obelisk.app to a writable Applications folder to update."),
            );
            return Outcome::Start;
        }
    }

    let downloads = home.join("updates");
    let _ = write_status(&home, "checking", &current, None, None);
    let update = match tauri::async_runtime::block_on(check(handle)) {
        Ok(Some(update)) => update,
        Ok(None) => {
            let _ = fs::remove_dir_all(&downloads);
            let _ = write_status(&home, "up_to_date", &current, None, None);
            return Outcome::Start;
        }
        Err(error) => {
            eprintln!("Obelisk could not check for updates: {error}");
            let _ = write_status(&home, "idle", &current, None, None);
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
        let _ = write_status(&home, "idle", &current, None, None);
        return Outcome::Start;
    }

    let state = handle.state::<State>();
    if !state.busy.swap(true, Ordering::AcqRel) {
        let version = update.version.clone();
        let _ = write_status(&home, "downloading", &current, Some(&version), None);
        set_menu(handle, &format!("Downloading Obelisk {version}…"), false);
        let handle = handle.clone();
        thread::spawn(move || {
            let _guard = BusyGuard(&handle.state::<State>().busy);
            finish_download(&handle, &home, &downloads, &current, update);
        });
    }
    Outcome::Start
}

/// Triggers a manual check (from the macOS menu or the Desk's update icon button), or restarts into
/// an already-downloaded update.
pub fn check_now(handle: AppHandle) {
    if !configured(handle.config()) {
        return;
    }
    if handle.state::<State>().ready().is_some() {
        restart_to_update(&handle);
        return;
    }
    if handle.state::<State>().busy.swap(true, Ordering::AcqRel) {
        return;
    }

    thread::spawn(move || {
        let _guard = BusyGuard(&handle.state::<State>().busy);
        let Ok(home) = handle.path().app_data_dir() else {
            return;
        };
        let current = current_version(&handle);
        match bundle() {
            Some(bundle) if replaceable(&bundle) => {}
            _ => {
                let _ = write_status(
                    &home,
                    "unavailable",
                    &current,
                    None,
                    Some("Move Obelisk.app to a writable Applications folder to update."),
                );
                return;
            }
        }

        let downloads = home.join("updates");
        let _ = write_status(&home, "checking", &current, None, None);
        set_menu(&handle, "Checking for Updates…", false);

        match tauri::async_runtime::block_on(check(&handle)) {
            Ok(Some(update)) => {
                let version = update.version.clone();
                if archive_path(&downloads, &version).exists() {
                    mark_ready(&handle, &home, &current, &version);
                } else {
                    let _ = write_status(&home, "downloading", &current, Some(&version), None);
                    set_menu(&handle, &format!("Downloading Obelisk {version}…"), false);
                    finish_download(&handle, &home, &downloads, &current, update);
                }
            }
            Ok(None) => {
                let _ = fs::remove_dir_all(&downloads);
                handle.state::<State>().set_ready(None);
                let _ = write_status(&home, "up_to_date", &current, None, None);
                set_menu(&handle, "Check for Updates…", true);
            }
            Err(error) => {
                eprintln!("Obelisk could not check for updates: {error}");
                let _ = write_status(&home, "error", &current, None, Some(&error.to_string()));
                set_menu(&handle, "Check for Updates…", true);
            }
        }
    });
}

/// Watches `OBELISK_HOME/update-command.json` so clicks on the Desk's update icon button trigger
/// checks or restarts in the shell.
pub fn watch_commands(handle: AppHandle, home: PathBuf) {
    if !configured(handle.config()) {
        return;
    }
    let current = current_version(&handle);
    if !home.join(STATUS_FILE).exists() {
        let _ = write_status(&home, "idle", &current, None, None);
    }
    thread::spawn(move || {
        loop {
            if let Some(command) = read_command(&home) {
                match command {
                    Command::Check => check_now(handle.clone()),
                    Command::Restart => restart_to_update(&handle),
                }
            }
            thread::sleep(COMMAND_POLL);
        }
    });
}

/// Stops Rails cleanly so nothing reads from the `.app` bundle, then restarts into `at_launch`
/// which verifies and swaps the already-downloaded archive on the splash screen.
fn restart_to_update(handle: &AppHandle) {
    handle.state::<Children>().stop();
    handle.restart();
}

fn finish_download(
    handle: &AppHandle,
    home: &Path,
    downloads: &Path,
    current: &str,
    update: Update,
) {
    let version = update.version.clone();
    match download(update, downloads) {
        Ok(()) => mark_ready(handle, home, current, &version),
        Err(error) => {
            eprintln!("Obelisk could not download an update: {error}");
            let _ = write_status(home, "error", current, None, Some(&error.to_string()));
            set_menu(handle, "Check for Updates…", true);
        }
    }
}

fn mark_ready(handle: &AppHandle, home: &Path, current: &str, version: &str) {
    handle.state::<State>().set_ready(Some(version.to_owned()));
    let _ = write_status(home, "ready", current, Some(version), None);
    set_menu(handle, &format!("Restart to Update to {version}…"), true);
}

fn set_menu(handle: &AppHandle, text: &str, enabled: bool) {
    if let Some(menu) = handle.menu()
        && let Some(item) = menu.get(MENU_ID)
        && let Some(menu_item) = item.as_menuitem()
    {
        let _ = menu_item.set_text(text);
        let _ = menu_item.set_enabled(enabled);
    }
}

fn current_version(handle: &AppHandle) -> String {
    handle.package_info().version.to_string()
}

fn write_status(
    home: &Path,
    state: &str,
    current: &str,
    version: Option<&str>,
    message: Option<&str>,
) -> io::Result<()> {
    fs::create_dir_all(home)?;
    let body = serde_json::json!({
        "state": state,
        "current": current,
        "version": version,
        "message": message,
    });
    let target = home.join(STATUS_FILE);
    let partial = home.join(format!("{STATUS_FILE}.part"));
    fs::write(&partial, body.to_string())?;
    fs::rename(&partial, &target)?;
    Ok(())
}

fn read_command(home: &Path) -> Option<Command> {
    let path = home.join(COMMAND_FILE);
    let raw = fs::read_to_string(&path).ok()?;
    let _ = fs::remove_file(&path);
    let parsed: serde_json::Value = serde_json::from_str(&raw).ok()?;
    match parsed.get("action").and_then(|v| v.as_str()) {
        Some("check") => Some(Command::Check),
        Some("restart") => Some(Command::Restart),
        _ => None,
    }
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

    #[test]
    fn status_is_written_atomically_as_json() {
        let dir = folder("status");
        write_status(&dir, "ready", "0.2.12", Some("0.2.13"), None).unwrap();
        let raw = fs::read_to_string(dir.join(STATUS_FILE)).unwrap();
        let parsed: serde_json::Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(parsed["state"], "ready");
        assert_eq!(parsed["current"], "0.2.12");
        assert_eq!(parsed["version"], "0.2.13");
        assert!(!dir.join(format!("{STATUS_FILE}.part")).exists());
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn command_is_read_once_and_removed() {
        let dir = folder("command");
        fs::write(dir.join(COMMAND_FILE), r#"{"action":"check"}"#).unwrap();
        assert_eq!(read_command(&dir), Some(Command::Check));
        assert_eq!(read_command(&dir), None);

        fs::write(dir.join(COMMAND_FILE), r#"{"action":"restart"}"#).unwrap();
        assert_eq!(read_command(&dir), Some(Command::Restart));
        assert_eq!(read_command(&dir), None);
        fs::remove_dir_all(dir).unwrap();
    }
}
