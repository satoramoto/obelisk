#!/usr/bin/env bash
# publish.sh <out dir> <version> <commit>: publishes a signed release as desktop-v<version>, tagged at <commit>,
# on OBELISK_RELEASES_REPO's GitHub Releases (this repository, public, so the app downloads with no token):
# the .dmg to install from, and the .app.tar.gz, its signature and latest.json for the updater. Reads
# GH_TOKEN, the job's own token, which may write this repository's contents.
. "$(dirname "$0")/lib.sh"

out=$1
version=$2
commit=$3
valid_version "$version" || die "Not a version: $version"
[[ $commit =~ ^[0-9a-f]{40}$ ]] || die "Not a commit: $commit"
name=Obelisk_${version}_aarch64
for file in "$name.dmg" "$name.app.tar.gz" "$name.app.tar.gz.sig" latest.json; do
  [ -f "$out/$file" ] || die "No $file in $out"
done

# latest.json goes up with the rest, in one release, so /releases/latest never points at a release
# without it. A version already released is refused rather than replaced. The release makes its tag.
gh release create "desktop-v$version" --repo "$OBELISK_RELEASES_REPO" --target "$commit" \
  --title "Obelisk $version" --notes "Obelisk $version, built from $commit." --latest \
  "$out/$name.dmg" "$out/$name.app.tar.gz" "$out/$name.app.tar.gz.sig" "$out/latest.json"
