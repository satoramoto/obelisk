// Obelisk's desktop shell (docs/desktop.md).
//
// The window opens on a splash page while the shell starts Rails on 127.0.0.1, with the databases in
// the app's own folder. Once Rails answers /up the window moves to the Desk. Quitting stops Rails.
// A released build first installs a newer version, if there is one, and restarts into it (update.rs).
// Everything Obelisk knows and shows is still Rails; this file only starts it and frames it.

mod keys;
mod rails;
mod update;

use std::io;
use std::thread;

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
        .setup(|app| {
            let rails = Rails::new(app.path().resource_dir()?, app.path().app_data_dir()?)?;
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
                if update::configured(handle.config()) {
                    match update::install_newer(&handle, say) {
                        Ok(Some(_)) => handle.restart(),
                        Ok(None) => {}
                        // Offline, the release site down, or a bundle that cannot be replaced (opened
                        // from the .dmg): start the version we have.
                        Err(error) => eprintln!("Obelisk could not update: {error}"),
                    }
                }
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
