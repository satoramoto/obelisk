# Obelisk as an installed app

Obelisk is a Progressive Web App: Chrome, Edge and Safari can install the Desk as an app of its own,
with its own window, Dock icon and app switcher entry. It is Rails 8's PWA scaffolding
(`Rails::PwaController`), nothing added.

## What is where

- `app/views/pwa/manifest.json.erb` at `/manifest.json`: the name, `start_url` `/`, `standalone`, and
  the Desk's dark colours (`--bg-app` `#08090b`).
- `app/views/pwa/service-worker.js` at `/service-worker.js`, registered by `app/javascript/application.js`.
- The icons in `public/`: the obelisk in cut glass over its reflection, on gemstone's emerald, the flat
  fallback of the desktop app's Liquid Glass icon (`docs/desktop.md`, "The icon").
  `icon.svg` (rounded) and `icon-maskable.svg` (full bleed, the mark inside the 80% safe zone) are the
  sources; the PNGs (`icon.png` 512, `icon-192.png`, `icon-maskable.png` 512, `apple-touch-icon.png`
  180) are renders of them at those sizes (`qlmanage -t -s 1024`, then `sips -z`). Redraw the PNGs
  when an SVG changes.
- `public/offline.html`: shown when the server cannot be reached.

## The service worker keeps only the shell

The Desk is live, so no market data is ever stored. The service worker:

- sends every page load to the server, and shows `offline.html` only when the server is not there;
- keeps `/assets/*` (Propshaft fingerprints them, so a kept copy is never stale) and the icons;
- leaves everything else to the network: the Desk's one-second refreshes, `/graphql`, `/watches`.

To change what it keeps, bump `SHELL` (`obelisk-shell-v1`) so the old cache is dropped.

## Installing it

Browsers only install from a secure origin, and `http://127.0.0.1:3000` and `http://localhost:3000`
count as one. Run `bin/dev`, open the Desk, then:

- **Chrome or Edge (macOS)**: the install icon at the right of the address bar, or ⋮ › Cast, save and
  share › Install page as app. It opens in its own window and lands in `~/Applications/Chrome Apps`.
- **Safari (macOS 14+)**: File › Add to Dock.

The app is the same server: it needs `bin/dev` running, and shows the offline page when it is not.
To remove it in Chrome, open the app, ⋮ › Uninstall Obelisk; in Safari, delete it from
`~/Applications`.
