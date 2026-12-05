#!/usr/bin/env bash
# sign-update.sh <out dir> <version>: signs the .app.tar.gz sign-macos.sh made with the updater's private key
# and writes latest.json, the manifest every released Obelisk reads at launch (docs/desktop.md, "Updates").
#
# The signature binds the version (`--app-version`), and the app is built with requireSignedVersion, so a
# manifest that pairs a new version number with an older, genuinely signed archive is refused.
# Reads TAURI_SIGNING_PRIVATE_KEY (the key file's contents, made with no password) and OBELISK_RELEASES_REPO,
# this repository, whose GitHub Releases serve the files. A dry run signs with a key made for the run.
. "$(dirname "$0")/lib.sh"

out=$1
version=$2
valid_version "$version" || die "Not a version: $version"
[[ ${OBELISK_RELEASES_REPO:-} =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || die "OBELISK_RELEASES_REPO is not owner/name"
archive=Obelisk_${version}_aarch64.app.tar.gz
[ -f "$out/$archive" ] || die "No $archive in $out"

# The Tauri CLI the app is built with, pinned (desktop.yml); its signer is the format the plugin reads.
tauri=(npx -y @tauri-apps/cli@2.13.0)
if dry_run; then
  key=$(mktemp -d)/dry-run.key
  "${tauri[@]}" signer generate --ci --password "" -w "$key" > /dev/null
  TAURI_SIGNING_PRIVATE_KEY=$(cat "$key")
  rm -f "$key" "$key.pub"
fi
TAURI_SIGNING_PRIVATE_KEY=$TAURI_SIGNING_PRIVATE_KEY TAURI_SIGNING_PRIVATE_KEY_PASSWORD="" \
  "${tauri[@]}" signer sign --app-version "$version" "$out/$archive"
unset TAURI_SIGNING_PRIVATE_KEY

jq -n \
  --arg version "$version" \
  --arg date "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg signature "$(cat "$out/$archive.sig")" \
  --arg url "https://github.com/$OBELISK_RELEASES_REPO/releases/download/desktop-v$version/$archive" \
  '{version: $version, pub_date: $date,
    platforms: {"darwin-aarch64": {signature: $signature, url: $url}}}' > "$out/latest.json"
cat "$out/latest.json"
