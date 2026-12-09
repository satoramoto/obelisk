// Obelisk's desktop shell (docs/desktop.md).
//
// The window opens on a splash page while the shell starts Rails on 127.0.0.1, with the databases in
// the app's own folder. Once Rails answers /up the window moves to the Desk. Quitting stops Rails.
// A released build installs a newer version it already downloaded, and restarts into it (update.rs).
// Everything Obelisk knows and shows is still Rails; this file only starts it and frames it.

mod keys;
mod rails;
mod update;

use std::io;
use std::thread;

use tauri::menu::{Menu, MenuItem};
use tauri::{AppHandle, Manager, RunEvent, Url};

use rails::{Children, Rails};

fn main() {
    let context = tauri::generate_context!();
    let mut builder = tauri::Builder::default();
    if update::configured(context.config()) {
        builder = builder.plugin(tauri_plugin_updater::Builder::new().build());
    }
    let app = builder
        .manage(Children::default())
        .manage(update::State::default())
        .on_menu_event(|handle, event| {
            if event.id() == update::MENU_ID {
                update::check_now(handle.clone());
            }
        })
        .setup(|app| {
            install_menu(app.handle())?;
            let home = app.path().app_data_dir()?;
            let rails = Rails::new(app.path().resource_dir()?, home.clone())?;
            // Rails takes a few seconds to boot: start it off the main thread, so the window draws
            // the splash meanwhile.
            let handle = app.handle().clone();
            thread::spawn(move || {
                let window = handle.get_webview_window("main").expect("the main window");
                let say = |line: &str| {
                    let _ = window.eval(format!(
                        "document.querySelector('p').textContent = {}",
                        js_string(line)
                    ));
                };
                // A newer version already downloaded is installed now; one not yet downloaded
                // downloads behind the Desk, for the next launch (update.rs).
                if update::configured(handle.config())
                    && let update::Outcome::Installed = update::at_launch(&handle, say)
                {
                    handle.restart();
                }
                update::watch_commands(handle.clone(), home);
                match start(&rails, &handle) {
                    Ok(desk) => {
                        let _ = window.navigate(desk);
                    }
                    Err(error) => say(&format!("Obelisk could not start: {error}")),
                }
            });
            Ok(())
        })
        .build(context)
        .expect("the Tauri app");

    app.run(|handle, event| {
        if let RunEvent::Exit = event {
            handle.state::<Children>().stop();
        }
    });
}

/// Inserts "Check for Updates…" into the macOS application menu right below About.
fn install_menu(handle: &AppHandle) -> tauri::Result<()> {
    let menu = Menu::default(handle)?;
    let configured = update::configured(handle.config());
    let label = if configured {
        "Check for Updates…"
    } else {
        "Updates Unavailable in Dev Build"
    };
    let item = MenuItem::with_id(handle, update::MENU_ID, label, configured, None::<&str>)?;
    if let Some(first) = menu.items()?.into_iter().next()
        && let Some(app_menu) = first.as_submenu()
    {
        let _ = app_menu.insert(&item, 1);
    }
    handle.set_menu(menu)?;
    Ok(())
}

/// Prepares the databases, starts the server, the feeds and the backfill of what was missed, and
/// returns the Desk's address once the server answers.
fn start(rails: &Rails, handle: &AppHandle) -> io::Result<Url> {
    let keys = keys::from_keychain();
    rails.prepare(&keys)?;
    rails.spawn(&keys, &handle.state::<Children>())?;
    rails.wait_until_up()?;
    Url::parse(&rails.url()).map_err(io::Error::other)
}

/// A Rust string as a JavaScript string literal, for the one line the splash page shows.
fn js_string(text: &str) -> String {
    let mut literal = String::from("\"");
    for c in text.chars() {
        match c {
            '"' | '\\' => {
                literal.push('\\');
                literal.push(c);
            }
            c if c.is_control() => literal.push(' '),
            c => literal.push(c),
        }
    }
    literal.push('"');
    literal
}
