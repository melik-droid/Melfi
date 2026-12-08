#!/usr/bin/env bash
# Succeeds only if the APK is signed with the release key alone, whose
# certificate digest is in android/release-cert.sha256.
# Usage: tool/verify_apk.sh file.apk
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"

die() {
  echo "verify_apk: $1" >&2
  exit 1
}

[ $# -eq 1 ] && [ -f "$1" ] || die "usage: tool/verify_apk.sh file.apk"

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [ -z "$sdk" ] && [ -f "$root/android/local.properties" ]; then
  sdk="$(sed -n 's/^sdk\.dir=//p' "$root/android/local.properties")"
fi
[ -d "$sdk/build-tools" ] || die "no Android SDK found; set ANDROID_HOME"
apksigner="$(ls -d "$sdk"/build-tools/*/apksigner 2>/dev/null | tail -n 1)"
[ -x "$apksigner" ] || die "no apksigner under $sdk/build-tools"

expected="$(tr -d '[:space:]' <"$root/android/release-cert.sha256")"
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || die "android/release-cert.sha256 is not a SHA-256 digest"

report="$("$apksigner" verify --print-certs "$1")" || die "the APK signature does not verify"
found="$(printf '%s\n' "$report" | sed -n 's/.*certificate SHA-256 digest: *//p' | sort -u)"

[ "$found" = "$expected" ] || die "signed with ${found:-nothing}, expected $expected"
echo "verify_apk: signed with the release key"
