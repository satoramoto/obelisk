# Shared helpers for the release scripts (docs/desktop.md, "Releases"). Sourced, never executed.
#
# These scripts run in the release job, which holds the Apple certificate and the updater's private
# key. They must never run repository code or anything inside the artifact: the app is data to sign,
# and every value that names a destination comes from the environment the workflow sets.
# Copied from gemstone's .github/release, trimmed to what Obelisk uses.

set -euo pipefail
# Without this, set -e does not apply inside $(...). macOS /bin/bash is 3.2, which lacks the option.
if [ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" = 4 ] && [ "${BASH_VERSINFO[1]}" -ge 4 ]; }; then
  shopt -s inherit_errexit
fi

# shellcheck disable=SC2034 # used by the scripts that source this file
release_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

die() {
  echo "::error::$*" >&2
  exit 1
}

# A pull request's build signs ad hoc and notarizes nothing: it proves the signing walk and the
# hardened runtime without any secret.
dry_run() {
  [ "${OBELISK_DRY_RUN:-false}" = true ]
}

# A release version: stable semver (x.y.z), no leading v. Prereleases have no channel (release-desktop.yml).
valid_version() {
  [[ $1 =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]
}
