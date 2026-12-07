// Rails, as child processes of the shell (docs/desktop.md, "What runs").
//
// The bundle carries Ruby and the app (desktop/bin/build-rails). The shell runs the app's bin/desktop
// `prepare` migrates the databases, then the server, feeds and account history run until the app
// quits. Backfill exits after filling the missed market history.

use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::Mutex;
use std::thread;
use std::time::{Duration, Instant};

/// How long Rails has to answer /up before the window says it could not start.
const BOOT_TIMEOUT: Duration = Duration::from_secs(90);
/// How long the feeds have to write what they hold after SIGTERM.
const STOP_TIMEOUT: Duration = Duration::from_secs(5);

/// Where and how Rails runs. Cheap to clone: it is a folder and a port.
#[derive(Clone)]
pub struct Rails {
    /// Ruby and bin/desktop, from the bundle or a checkout.
    ruby: PathBuf,
    script: PathBuf,
    /// The app's own folder: the databases, the log, the secret key base.
    home: PathBuf,
    /// The loopback port the server listens on, picked free at launch.
    port: u16,
}

impl Rails {
    /// `resources` is the bundle's Resources folder, where Tauri put build/rails (tauri.conf.json).
    /// In development OBELISK_RUBY and OBELISK_APP stand in for it: any Ruby 4, and a checkout.
    pub fn new(resources: PathBuf, home: PathBuf) -> io::Result<Self> {
        fs::create_dir_all(&home)?;
        let ruby =
            env_path("OBELISK_RUBY").unwrap_or_else(|| resources.join("rails/ruby/bin/ruby"));
        let app = env_path("OBELISK_APP").unwrap_or_else(|| resources.join("rails/app"));
        Ok(Self {
            ruby,
            script: app.join("bin/desktop"),
            home,
            port: free_port()?,
        })
    }

    pub fn url(&self) -> String {
        format!("http://127.0.0.1:{}/", self.port)
    }

    /// Makes or migrates the databases, and returns once that is done.
    pub fn prepare(&self, keys: &[(String, String)]) -> io::Result<()> {
        let status = self.command("prepare", keys)?.status()?;
        if status.success() {
            Ok(())
        } else {
            Err(io::Error::other(format!(
                "preparing the databases failed ({status}); see {}",
                self.log_path().display()
            )))
        }
    }

    /// Starts the server, feeds and private account history until `Children::stop`, plus backfill of what was
    /// missed while the app was closed, which exits once it is done or is stopped with the others.
    pub fn spawn(&self, keys: &[(String, String)], children: &Children) -> io::Result<()> {
        for mode in ["server", "feeds", "backfill", "accounts"] {
            let child = self.command(mode, keys)?.spawn()?;
            children.0.lock().unwrap().push(child);
        }
        Ok(())
    }

    /// Rails is up once GET /up answers 200 (Rails::HealthController).
    pub fn wait_until_up(&self) -> io::Result<()> {
        let deadline = Instant::now() + BOOT_TIMEOUT;
        while Instant::now() < deadline {
            if health_check(self.port).unwrap_or(false) {
                return Ok(());
            }
            thread::sleep(Duration::from_millis(250));
        }
        Err(io::Error::new(
            io::ErrorKind::TimedOut,
            format!(
                "Rails did not answer in time; see {}",
                self.log_path().display()
            ),
        ))
    }

    fn command(&self, mode: &str, keys: &[(String, String)]) -> io::Result<Command> {
        let log = OpenOptions::new()
            .create(true)
            .append(true)
            .open(self.log_path())?;
        let mut command = Command::new(&self.ruby);
        command
            .arg(&self.script)
            .arg(mode)
            .env("OBELISK_HOME", &self.home)
            .env("PORT", self.port.to_string())
            .env("SECRET_KEY_BASE", self.secret_key_base()?)
            .envs(keys.iter().map(|(name, value)| (name, value)))
            .stdin(Stdio::null())
            .stdout(log.try_clone()?)
            .stderr(log);
        Ok(command)
    }

    fn log_path(&self) -> PathBuf {
        self.home.join("obelisk.log")
    }

    /// Rails signs its cookies with this. Made once, kept in the app's folder, readable by this user
    /// alone. It guards nothing beyond this machine, so it does not need the Keychain.
    fn secret_key_base(&self) -> io::Result<String> {
        let path = self.home.join("secret_key_base");
        if let Ok(secret) = fs::read_to_string(&path) {
            return Ok(secret.trim().to_owned());
        }
        let mut bytes = [0u8; 64];
        File::open("/dev/urandom")?.read_exact(&mut bytes)?;
        let secret: String = bytes.iter().map(|b| format!("{b:02x}")).collect();
        private_file(&path)?.write_all(secret.as_bytes())?;
        Ok(secret)
    }
}

/// The server and the feeds while they run, so quitting the app can stop them.
#[derive(Default)]
pub struct Children(Mutex<Vec<Child>>);

impl Children {
    /// Asks each child to stop with SIGTERM, then makes sure it has.
    pub fn stop(&self) {
        let mut children = self.0.lock().unwrap();
        for child in children.iter() {
            // SAFETY: kill(2) on a pid this process spawned and has not yet reaped.
            unsafe { libc::kill(child.id() as libc::pid_t, libc::SIGTERM) };
        }
        let deadline = Instant::now() + STOP_TIMEOUT;
        for child in children.iter_mut() {
            while Instant::now() < deadline && matches!(child.try_wait(), Ok(None)) {
                thread::sleep(Duration::from_millis(50));
            }
            let _ = child.kill();
            let _ = child.wait();
        }
        children.clear();
    }
}

fn env_path(name: &str) -> Option<PathBuf> {
    std::env::var_os(name).map(PathBuf::from)
}

/// A port nothing listens on now. The OS picks it; the listener closes before Rails binds it.
fn free_port() -> io::Result<u16> {
    Ok(TcpListener::bind("127.0.0.1:0")?.local_addr()?.port())
}

fn health_check(port: u16) -> io::Result<bool> {
    let mut stream = TcpStream::connect(("127.0.0.1", port))?;
    stream.set_read_timeout(Some(Duration::from_secs(2)))?;
    stream.write_all(b"GET /up HTTP/1.0\r\nHost: 127.0.0.1\r\n\r\n")?;
    let mut status_line = [0u8; 12];
    stream.read_exact(&mut status_line)?;
    Ok(status_line.ends_with(b" 200"))
}

fn private_file(path: &Path) -> io::Result<File> {
    use std::os::unix::fs::OpenOptionsExt;
    OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(path)
}
