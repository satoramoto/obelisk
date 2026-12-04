// Obelisk's desktop shell (docs/desktop.md).
//
// The window opens on a splash page while the shell starts Rails on 127.0.0.1, with the databases in
// the app's own folder. Once Rails answers /up the window moves to the Desk. Quitting stops Rails.
// Everything Obelisk knows and shows is still Rails; this file only starts it and frames it.

mod keys;
mod rails;

use std::io;
use std::thread;

use tauri::{AppHandle, Manager, RunEvent, Url};

use rails::{Children, Rails};

fn main() {
    let app = tauri::Builder::default()
        .manage(Children::default())
        .setup(|app| {
            let rails = Rails::new(app.path().resource_dir()?, app.path().app_data_dir()?)?;
            // Rails takes a few seconds to boot: start it off the main thread, so the window draws
            // the splash meanwhile.
            let handle = app.handle().clone();
            thread::spawn(move || {
                let started = start(&rails, &handle);
                let window = handle.get_webview_window("main").expect("the main window");
                match started {
                    Ok(desk) => {
                        let _ = window.navigate(desk);
                    }
                    Err(error) => {
                        let message = format!("Obelisk could not start: {error}");
                        let _ = window.eval(format!(
                            "document.querySelector('p').textContent = {}",
                            js_string(&message)
                        ));
                    }
                }
            });
            Ok(())
        })
        .build(tauri::generate_context!())
        .expect("the Tauri app");

    app.run(|handle, event| {
        if let RunEvent::Exit = event {
            handle.state::<Children>().stop();
        }
    });
}

/// Prepares the databases, starts the server and the feeds, and returns the Desk's address once the
/// server answers.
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
