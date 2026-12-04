#!/usr/bin/env bash
# sign-macos.sh <Obelisk.app.tar> <out dir>: signs Obelisk.app inside-out with the hardened runtime, notarizes
# and staples it, then builds the .dmg (signed, notarized and stapled too) and the .app.tar.gz the updater
# downloads, both from the stapled app. After gemstone's sign-desktop-macos.sh.
#
# Tauri's bundler signs the shell and the bundle but not the Mach-O files among its resources, and Obelisk
# carries Ruby and every native gem there (Contents/Resources/rails): notarization refuses an app with one
# unsigned. So the app is built unsigned (`tauri build --bundles app`) and signed here, every file.
#
# A dry run (OBELISK_DRY_RUN=true, a pull request) signs ad hoc and notarizes nothing.
# Signing reads the Developer ID identity from build.keychain (import-certificate.sh). Notarization reads
# APPLE_NOTARY_KEY (the .p8's contents), APPLE_NOTARY_KEY_ID and APPLE_NOTARY_ISSUER_ID.
# Writes Obelisk_<version>_aarch64.dmg and Obelisk_<version>_aarch64.app.tar.gz to <out dir>, and prints the
# version, read from the app's Info.plist, as `version=<version>` on its last line.
. "$(dirname "$0")/lib.sh"

tarball=$1
out=$2
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

identity=- timestamp=--timestamp=none ruby_entitlements=$release_dir/entitlements/ruby-dry-run.plist
if ! dry_run; then
  identity=$(security find-identity -v -p codesigning build.keychain | sed -n 's/.*"\(Developer ID Application:.*\)"/\1/p' | head -n 1)
  [ -n "$identity" ] || die "Developer ID Application identity not found"
  timestamp=--timestamp ruby_entitlements=$release_dir/entitlements/ruby.plist
fi

mkdir "$work/app"
tar -xf "$tarball" -C "$work/app"
app=$work/app/Obelisk.app
[ -d "$app" ] && [ "$(find "$work/app" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')" = 1 ] || die "Expected Obelisk.app alone in $tarball"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
valid_version "$version" || die "Not a version: $version"
if [ -n "${OBELISK_VERSION:-}" ] && [ "$version" != "$OBELISK_VERSION" ]; then
  die "The app says $version; the release is $OBELISK_VERSION"
fi
name=Obelisk_${version}_aarch64

# codesign says "replacing existing signature" for every file the linker signed; anything else it says is kept.
sign() {
  local entitlements=()
  [ -z "${2:-}" ] || entitlements=(--entitlements "$2")
  codesign --force "$timestamp" --options runtime ${entitlements[@]+"${entitlements[@]}"} --sign "$identity" "$1" \
    2> >(grep -v ": replacing existing signature$" >&2)
}

# Every Mach-O file in the bundle, deepest first, so each is signed before what contains it is sealed.
list=$work/mach-o
find "$app/Contents" -type f -print0 | while IFS= read -r -d '' file; do
  case "$(file -b --mime-type "$file")" in application/x-mach-binary*) printf '%s\n' "$file" ;; esac
done | awk -F/ '{ print NF "\t" $0 }' | sort -t "$(printf '\t')" -k1,1nr | cut -f2- > "$list"
echo "Signing $(wc -l < "$list" | tr -d ' ') Mach-O files in Obelisk.app"
while IFS= read -r item; do
  if [ "$item" = "$app/Contents/Resources/rails/ruby/bin/ruby" ]; then
    sign "$item" "$ruby_entitlements"
  else
    sign "$item"
  fi
done < "$list"
sign "$app"
codesign --verify --deep --strict --verbose=2 "$app"

notarize() {
  local key
  key=$(mktemp)
  printf '%s\n' "$APPLE_NOTARY_KEY" > "$key"
  xcrun notarytool submit "$1" --key "$key" --key-id "$APPLE_NOTARY_KEY_ID" --issuer "$APPLE_NOTARY_ISSUER_ID" \
    --wait --timeout 60m --output-format json > "$work/notary.json"
  rm -f "$key"
  cat "$work/notary.json"
  [ "$(jq -r .status "$work/notary.json")" = Accepted ] || die "Notarization of $(basename "$1") was not accepted"
}

if ! dry_run; then
  ditto -c -k --sequesterRsrc --keepParent "$app" "$work/Obelisk.zip"
  notarize "$work/Obelisk.zip"
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  spctl --assess --type execute --verbose=2 "$app"
fi

# The .dmg, as Tauri lays it out: the app and a link to /Applications.
staging=$work/dmg
mkdir "$staging"
ditto "$app" "$staging/Obelisk.app"
ln -s /Applications "$staging/Applications"
hdiutil create -volname Obelisk -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$out/$name.dmg"
if ! dry_run; then
  codesign --force --timestamp --sign "$identity" "$out/$name.dmg"
  notarize "$out/$name.dmg"
  xcrun stapler staple "$out/$name.dmg"
fi

# What the updater downloads: the stapled app alone at the archive's top (tauri-plugin-updater's
# expected layout), without macOS metadata files.
COPYFILE_DISABLE=1 tar --no-mac-metadata -czf "$out/$name.app.tar.gz" -C "$work/app" Obelisk.app

echo "version=$version"
