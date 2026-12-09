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
   `bin/dev` does in a terminal, and beside them `bin/desktop backfill`, which fills in what was
   missed while the app was closed and exits;
4. moves the window to the Desk once `/up` answers;
5. on quit, sends each SIGTERM, so the feeds write what they hold, as ^C does.

### What was missed while it was closed

The shell also starts `bin/desktop accounts`: read-only personal buys and sells, on launch and every
five minutes after the preceding import finishes. Missing keys show Not connected in **History**;
source failures keep saved records and retry next cycle. See [cost-basis.md](cost-basis.md#buy-and-sell-history-in-the-desk).

Nothing is saved while the app is closed, so each launch backfills the gap (`Backfill.missed`,
`docs/backfill.md`): every watched market, from the newest minute candle any market has to the moment
the feeds start, from the exchanges' public trade history. A first launch, or one more than three days
after the last, fills the last 72 hours. It runs beside the feeds and the Desk, which work meanwhile; a
minute already saved keeps its candle. A gap of an hour takes seconds; three days take about twenty
minutes, mostly Coinbase BTC-USD's millions of trades. `obelisk.log` shows each market's line as it
finishes (`Backfill:`). Quitting stops it, and the markets it finished are kept. The next launch
starts from the newest minute saved, which the feeds wrote, so what the stopped backfill had not
reached stays a gap until a backfill of that span (`bin/rails backfill:trades`, `HOURS=`) is run.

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
read-only, starts the Rails inside the app there without a window, and checks the Desk answers, on
127.0.0.1 and nowhere else (`bin/desktop` sets `BINDING`, or Rails would listen on every interface). The
bundle must never be written to: opened from the .dmg it is read-only, and in /Applications a write
would break its signature. So `build-rails` ships the `tmp/` folders `rails server` insists on making,
and everything Rails writes goes to the app's own folder.

GitHub builds it on every pull request that touches the desktop app
(`.github/workflows/desktop.yml`, on `macos-15`), the way a release does, and main is built by the
release itself ("Releases"): the app unsigned
(`tauri build --bundles app`), then signed by the release's own script as a dry run, ad hoc and with
no secrets (see "Releases"), then the smoke test on the `.dmg` that made. The run's artifact,
`Obelisk-macOS`, is that `.dmg`; `Obelisk-app` is the unsigned app a release signs. It caches `desktop/build/deps` and Cargo's build, each restored from the newest earlier run, since
both rebuild only what changed. Its `macos` check is required on main, so it runs on every pull
request and is skipped, which counts as passing, when nothing the app is built from has changed.

### Developing the shell

To run the shell against a checkout instead of a built bundle, point it at any Ruby 4 and the repo:

    cd desktop
    OBELISK_RUBY=$(mise which ruby) OBELISK_APP=$PWD/.. cargo run

## Releases

Every push to main that matches the `paths` filter in `.github/workflows/release-desktop.yml` starts
a release automatically. Installed copies download the update in the background and install it on
the next launch after the download finishes.

The first version is `0.2.0`. After that, the workflow increments the patch of the highest
`desktop-v` tag. To move the minor or major, run the workflow by hand with that version.

    gh workflow run release-desktop.yml --ref main -f version=0.3.0

A running release finishes. A newer qualifying push replaces any release still waiting in the queue.

1. `check` requires main and a stable `x.y.z` version higher than any existing desktop release tag.
2. `build` is `desktop.yml` with the version: the app is built at that version with the updater's
   settings in it, unsigned, and passes the same dry-run signing and smoke test as a pull request.
   A failure here stops the release, so a build that does not start is never published.
3. `release`, in the `release` environment, checks out only `.github/release/` and runs those scripts
   on the app `build` uploaded, checked against the digest it reported. It never runs repository code,
   so the code that holds the keys is the few scripts there. This is gemstone's boundary
   (gemstone's `.github/release/README.md`), and the scripts are gemstone's where they can be:
   - `import-certificate.sh` puts the Developer ID certificate in a keychain for the run;
   - `sign-macos.sh` signs every Mach-O file in the app, deepest first, then the app, with the
     hardened runtime and a secure timestamp; notarizes it and staples the ticket; makes the `.dmg`
     from the stapled app, signs, notarizes and staples that too; and makes the `.app.tar.gz` the
     updater downloads;
   - `sign-update.sh` signs the `.app.tar.gz` with the updater's key, bound to the version, and
     writes `latest.json`;
   - `publish.sh` publishes the four files as `desktop-v<version>`, marks the release latest,
     and tags the commit it was built from. GitHub HTTP 5xx failures are retried up to three times
     after 2, 4 and 8 seconds. Other failures stop immediately, including a failed cleanup of a
     partial draft; the script never replaces an existing published release.

### Why the app is signed by a script, not by Tauri

Tauri's bundler signs the shell and the bundle, and can notarize, but it does not sign the Mach-O
files among the resources (tauri-bundler 2.13, `bundle/macos/app.rs`), and Obelisk carries Ruby and
every native gem there: 267 Mach-O files with the shell. Notarization refuses an app with one
unsigned. So the app is built unsigned and signed whole by `sign-macos.sh`, after gemstone's
`sign-desktop-macos.sh`.

Under the hardened runtime, which notarization requires, Ruby needs one entitlement,
`com.apple.security.cs.allow-unsigned-executable-memory` (`.github/release/entitlements/ruby.plist`):
YJIT, which Rails turns on, makes the memory it writes machine code to executable with `mprotect`, not
`MAP_JIT`, so `allow-jit` is not enough, and without it the kernel kills Ruby the first time YJIT
compiles. Tried 2026-12-04 with an Apple Development certificate: signed so, the bundled Rails passed
the smoke test, with library validation on. The shell needs no entitlements.

A pull request's dry run signs ad hoc. An ad hoc signature has no Team ID, so library validation
would refuse every extension Ruby loads; the dry run alone also turns that off
(`entitlements/ruby-dry-run.plist`), and is otherwise what a release signs.

### Where the keys are

In the `release` environment's secrets on GitHub, which only a run of this workflow on main can read.
Each is handed to the one step that needs it. Their source is 1Password (the Agents vault):
`bin/release-secrets` copies them there, reading each with
`op read` and passing it to `gh secret set` on standard input, so no value is printed or kept on disk.

| Secret or variable | What it is | From 1Password |
| --- | --- | --- |
| `APPLE_SIGNING_CERTIFICATE` | the Developer ID Application certificate, a base64 `.p12` | "Apple Signing Cert p12" |
| `APPLE_SIGNING_CERTIFICATE_PASSWORD` | its password | "Apple Developer Cert Password" |
| `APPLE_NOTARY_KEY` | the App Store Connect API key (`.p8`) notarytool signs in with | "Apple App Store Connect notarize-ci key" |
| `APPLE_NOTARY_KEY_ID`, `APPLE_NOTARY_ISSUER_ID` | that key's ids: repository variables | the same item's fields |
| `TAURI_SIGNING_PRIVATE_KEY` | the updater's minisign private key, no password | "Obelisk updater key" |
| `OBELISK_UPDATER_PUBKEY` | the updater's public key: a repository variable, built into each release | the same item |

Publishing needs no token of its own: the job's `GITHUB_TOKEN` writes this repository's releases.

The updater's keys are Obelisk's alone: a key that can sign an update for one app should not be able
to sign one for another. `bin/release-secrets` makes them with the Tauri CLI the first time and puts
both halves in that 1Password item; the private key is written nowhere else.

Lose the private key and the apps already installed can never update again. A stolen one can sign an
update every installed Obelisk will take, so it lives only in 1Password and the `release` environment.

## Updates

A released Obelisk checks for a newer version each time it opens (`desktop/src/update.rs`, with
`tauri-plugin-updater`), and a download never holds up the Desk. While the splash shows it fetches
`https://github.com/satoramoto/obelisk/releases/latest/download/latest.json`, giving up after ten
seconds. If that names a higher version:

- **Not downloaded yet:** Rails starts at once, and the `.app.tar.gz` downloads behind the Desk. Its
  signature is checked against the public key the app was built with, and it is kept in the app's
  folder (`updates/`), written whole under another name and then renamed, so a launch never reads
  half a file. A download that fails, or is cut short by quitting, starts over at the next launch.
- **Downloaded:** before Rails starts, the splash says "Updating Obelisk to 0.2.0…", the archive is
  checked against its signature again, the bundle is replaced, and the app restarts into the new
  version: seconds, from the disk. Nothing reads from the bundle while it is replaced, since Rails
  has not started. If `latest.json` has moved past the downloaded version, the old download is
  dropped and the new one fetched.

A bundle that cannot be replaced is never updated, and so downloads nothing: one opened from the
`.dmg` (a read-only volume), one Gatekeeper translocated, or one in a folder the user cannot write
to, which would otherwise mean a password prompt. Offline, the app starts the version it has.

While running, a released app also shows a clickable update icon button in the Desk's top bar (and
**Obelisk → Check for Updates…** in the macOS menu bar). Clicking it triggers a check immediately;
once a newer version is downloaded and verified, the button highlights with the new version badge
and one click stops Rails cleanly and restarts into the update. The shell and Rails coordinate via
`update-status.json` and `update-command.json` in `OBELISK_HOME`, keeping
`desktop/capabilities/default.json` at zero webview permissions.

The signature covers the version as well as the file, and the app is built with
`requireSignedVersion`, so a `latest.json` that pairs a new version number with an older genuine
archive is refused. TLS is the system's (`native-tls`), so no second TLS stack is compiled in.

Only a release checks. Its build adds the updater's settings (`plugins.updater`: the public key, the
address and `requireSignedVersion`) with `tauri build --config`; `tauri.conf.json` has none
(`update.rs` tests that), so a pull request's build, a local build and `cargo run` never ask the
network, and the plugin is not even loaded.

This repository is public (2026-12-05), so the app downloads from its releases with no token. The
app reads whichever release is marked latest, so a release of anything else here must be made with
`--latest=false`, or every installed Obelisk would look for `latest.json` in it and find none.

The updater was tried end to end with a throwaway key and a `latest.json` served on 127.0.0.1: on
2026-12-05 a 0.0.1 build served the Desk in 4 seconds while 0.0.2 downloaded behind it; opened again,
it installed 0.0.2 from the disk in 4 seconds and restarted into it; and opened from its read-only
`.dmg` it served the Desk in 4 seconds and asked the update server nothing.

## What the desktop app does not have yet

- **TimescaleDB.** The app runs on SQLite, so the query API's `signals`, `bars` and `spreads` are
  empty, and the continuous aggregates, compression and retention in `docs/timescale.md` do not run.
  The Desk and everything else work as on SQLite today. The way back, when it is wanted, is to point
  the app at holocron-1 rather than to run PostgreSQL on the Mac.
- **The Rust engine.** It writes to PostgreSQL only (`docs/engine.md`), so the app runs the Ruby feeds.
  It can join as a second child process once it writes SQLite too, or once the app uses holocron-1.
- **A first install.** A pull request's build is signed ad hoc, so macOS stops them the first time: right-click Obelisk.app, Open, then Open
  again. Those builds never update themselves; install a release's `.dmg` once and it does from then
  on.
- **Intel Macs.** Releases are built on Apple silicon (`macos-15`) for it alone (`darwin-aarch64` in
  `latest.json`).
- **The rest of a Mac app.** The Dock brings back the running copy, but `open -n` would start a second
  Rails and second feeds; a single-instance guard and a menu bar item are not built yet.
- **Running beside `bin/dev`.** The app has its own databases, apart from a checkout's `storage/`, but
  both would hear the same exchanges.
- **Windows and Linux.** The shell builds there; `build-rails` and the Keychain item names are macOS
  first.
