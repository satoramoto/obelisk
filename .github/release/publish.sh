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

# gh uploads into a draft and publishes only after all four files arrive. On failure it removes
# that draft. Retry the whole command only for GitHub 5xx responses, and stop if cleanup failed;
# another create could otherwise leave a second draft. Existing published releases stay refused.
publish_logs=$(mktemp -d)
trap 'rm -rf "$publish_logs"' EXIT
attempt=1
while true; do
  if gh release create "desktop-v$version" --repo "$OBELISK_RELEASES_REPO" --target "$commit" \
    --title "Obelisk $version" --notes "Obelisk $version, built from $commit." --latest \
    "$out/$name.dmg" "$out/$name.app.tar.gz" "$out/$name.app.tar.gz.sig" "$out/latest.json" \
    >"$publish_logs/output" 2>"$publish_logs/error"; then
    cat "$publish_logs/output"
    cat "$publish_logs/error" >&2
    exit 0
  else
    status=$?
  fi
  cat "$publish_logs/output"
  cat "$publish_logs/error" >&2
  if [ "$attempt" -ge 4 ] ||
    ! grep -Eq 'HTTP 5[0-9]{2}([^0-9]|$)' "$publish_logs/error" ||
    grep -Eq 'HTTP [1-4][0-9]{2}([^0-9]|$)|cleaning up draft failed' "$publish_logs/error"; then
    exit "$status"
  fi
  delay=$((2 ** attempt))
  echo "::warning::GitHub returned a server error; retrying publish in ${delay}s (attempt $((attempt + 1))/4)" >&2
  sleep "$delay"
  attempt=$((attempt + 1))
done
