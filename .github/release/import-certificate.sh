#!/usr/bin/env bash
# Puts the Developer ID certificate (APPLE_SIGNING_CERTIFICATE, a base64 .p12, opened with
# APPLE_SIGNING_CERTIFICATE_PASSWORD, or none) in a keychain of its own for this run, where codesign finds it.
# Copied from gemstone's .github/release; the password is Obelisk's addition.
set -euo pipefail
umask 077
cert="$RUNNER_TEMP/cert.p12"
trap 'rm -f "$cert"' EXIT
keychain_password=$(openssl rand -base64 32)
printf '%s' "$APPLE_SIGNING_CERTIFICATE" | base64 --decode > "$cert"
cert_password=${APPLE_SIGNING_CERTIFICATE_PASSWORD:-}
unset APPLE_SIGNING_CERTIFICATE APPLE_SIGNING_CERTIFICATE_PASSWORD
security create-keychain -p "$keychain_password" build.keychain
security set-keychain-settings -lut 21600 build.keychain
security unlock-keychain -p "$keychain_password" build.keychain
security import "$cert" -k build.keychain -P "$cert_password" -T /usr/bin/codesign -T /usr/bin/security -T /usr/bin/productsign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$keychain_password" build.keychain > /dev/null
security list-keychains -d user -s build.keychain $(security list-keychains -d user | tr -d '"')
