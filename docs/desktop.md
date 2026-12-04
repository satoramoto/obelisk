# Obelisk as a desktop app

Status: prototype, 2026-12-04. Satoshi wanted Obelisk installed like the rest of their apps, and kept
on Rails. Obelisk.app is a native macOS window (Tauri) around the same Rails app, which it starts on
this Mac. Double-click it; nothing else to install, no terminal, no database server.

## The shape

    Obelisk.app
    ├── Contents/MacOS/obelisk-desktop      the Tauri shell (desktop/src), about 300 lines of Rust
    └── Contents/Resources/rails/
        ├── ruby/                           Ruby 4.0.9, built to run from any folder
        └── app/                            this Rails app, its gems and its compiled assets

The shell:

1. opens the window on a splash page (`desktop/splash`);
2. picks a free port on 127.0.0.1 and runs `bin/desktop prepare`, which makes or migrates the
   databases;
3. starts `bin/desktop server` and `bin/desktop feeds`, the web server and the feeds process, as
   `bin/dev` does in a terminal;
4. moves the window to the Desk once `/up` answers;
5. on quit, sends both SIGTERM, so the feeds write what they hold, as ^C does.

Rails runs in its own environment, `desktop` (`config/environments/desktop.rb`): production's settings,
without SSL on loopback, answering only to `127.0.0.1` and `localhost` so a web page that rebinds its
name cannot reach it. Its four SQLite files (the app, Solid Cache, Queue and Cable) and its log are in
the app's own folder, `~/Library/Application Support/com.satoramoto.obelisk`, since the bundle is
read-only. `obelisk.log` there is where to look when it does not start.

The window is the system's WebKit, so the app is small and there is no Chromium. The Desk has no way to
call into Rust (`desktop/capabilities/default.json` grants nothing): it is a web page, as in a browser.

## The keys

Rails reads the exchange keys from environment variables (`config/accounts.env`). In a terminal,
`op run` fills them from 1Password. In the app, the shell fills them from the login keychain, service
`Obelisk`, one item per variable (`desktop/src/keys.rs`). To put the Coinbase key there from 1Password:

    security add-generic-password -U -s Obelisk -a COINBASE_KEY \
      -w "$(op read 'op://Opal/Coinbase Obelisk Read/x3c6lszjix7wleilh544bfcxty')"

`KRAKEN_API_KEY` and `KRAKEN_PRIVATE_KEY` go the same way. macOS asks once whether Obelisk may read
each item; "Always Allow" keeps it from asking again. A key that is not there is skipped, as now.

## The Rails bundle

`desktop/bin/build-rails` makes `desktop/build/rails`:

- **Ruby**, from ruby-lang.org, configured with `--enable-load-relative` so it finds its library from
  wherever its executable is. OpenSSL 3.5 (LTS) and libyaml are compiled in statically, so it needs
  nothing from Homebrew. The script fails if anything in the folder loads a library the OS does not
  ship.
- **The app**: what git tracks, without `ui/`, `engine/`, `desktop/` and `test/`; its gems installed
  into `vendor/bundle` without the development and test groups; `assets:precompile` run.

Every download is pinned by SHA-256. What it compiles (OpenSSL, Ruby, the gems with their extensions) is kept in
`desktop/build/deps`, each in a folder named for the versions it was built from, so only the first run
pays for it (about ten minutes); after that a run takes about twenty seconds. A folder from versions
no longer pinned is removed, never reused.

### Why not one binary (Tebako)

The first plan was Tebako, which packs Ruby and an app into one executable. Tried 2026-12-04 with
Tebako 0.15.9: it knows Ruby up to 4.0.6, not our 4.0.9, and its Ruby 4.0.6 runtime failed before
packing anything (`File.lstat` of its own in-memory filesystem's root, `Errno::ENOENT`). A Mac app is
already a folder, so a single file buys nothing here, and a Ruby that runs from any folder has no
virtual filesystem to work around: Bootsnap, SQLite and Puma see ordinary files.

## The icon

`desktop/icons/Obelisk.icon` is the app icon for macOS 26 and later: an Icon Composer package, set up
like gemstone's (`design/app-icons` there), following Apple's app-icon guidance for Liquid Glass. Its
layers are flat, opaque white SVGs on a 1024 canvas (`Assets/`): the obelisk (`body`), a brighter
left face over it (`face`), and its reflection below. `icon.json` holds what the system draws from
them: gemstone's emerald as the background gradient (a deeper one in dark mode), each layer's
opacity, and glass, translucency and specular highlights per group. No highlights, bevels or shadows
are drawn into the layers; the system adds them. Open it in Icon Composer to see the default, dark,
clear and tinted looks.

The Tauri bundler compiles it with `actool` into the app's `Assets.car` and sets `CFBundleIconName`,
when Xcode 26 or later is installed; with an older Xcode it skips that with a warning and the app
uses `icon.icns`. `icon.icns`, `icon.ico` and the PNGs beside it are the flat fallback, the same
drawing as `public/icon.svg` (`docs/pwa.md`): render it at 1024 with `qlmanage -t -s 1024`, size
the PNGs and an iconset with `sips -z`, then `iconutil -c icns`.

To check the package compiles: `xcrun actool --compile /tmp/obelisk-icon --platform macosx
--minimum-deployment-target 13.0 --app-icon Obelisk --output-partial-info-plist /tmp/obelisk-icon/info.plist
desktop/icons/Obelisk.icon`.

## Build it

On a Mac with Xcode's command line tools, Rust (rustup) and Node:

    desktop/bin/build-rails
    cd desktop && npx @tauri-apps/cli@2.13.0 build
    open target/release/bundle/macos/Obelisk.app

`desktop/bin/smoke-test target/release/bundle/dmg/Obelisk_0.1.0_aarch64.dmg` mounts the .dmg
read-only, starts the Rails inside the app there without a window, and checks the Desk answers. The
bundle must never be written to: opened from the .dmg it is read-only, and in /Applications a write
would break its signature. So `build-rails` ships the `tmp/` folders `rails server` insists on making,
and everything Rails writes goes to the app's own folder.

GitHub builds the same on every pull request that touches the desktop app, and on main
(`.github/workflows/desktop.yml`, on `macos-15`). The run's artifact, `Obelisk-macOS`, is the `.dmg`.
It caches `desktop/build/deps` and Cargo's build, each restored from the newest earlier run, since
both rebuild only what changed. Its `macos` check is required on main, so it runs on every pull
request and is skipped, which counts as passing, when nothing the app is built from has changed.

### Developing the shell

To run the shell against a checkout instead of a built bundle, point it at any Ruby 4 and the repo:

    cd desktop
    OBELISK_RUBY=$(mise which ruby) OBELISK_APP=$PWD/.. cargo run

## What the desktop app does not have yet

- **TimescaleDB.** The app runs on SQLite, so the query API's `signals`, `bars` and `spreads` are
  empty, and the continuous aggregates, compression and retention in `docs/timescale.md` do not run.
  The Desk and everything else work as on SQLite today. The way back, when it is wanted, is to point
  the app at holocron-1 rather than to run PostgreSQL on the Mac.
- **The Rust engine.** It writes to PostgreSQL only (`docs/engine.md`), so the app runs the Ruby feeds.
  It can join as a second child process once it writes SQLite too, or once the app uses holocron-1.
- **Signing.** The app is signed ad hoc, not with a Developer ID, so macOS stops it the first time:
  right-click Obelisk.app, Open, then Open again. Signing and notarizing need an Apple Developer
  account (99 USD a year); after that Tauri's updater can ship new versions by itself.
- **The rest of a Mac app.** The Dock brings back the running copy, but `open -n` would start a second
  Rails and second feeds; a single-instance guard, a menu bar item and the updater are not built yet.
- **Running beside `bin/dev`.** The app has its own databases, apart from a checkout's `storage/`, but
  both would hear the same exchanges.
- **Windows and Linux.** The shell builds there; `build-rails` and the Keychain item names are macOS
  first.
