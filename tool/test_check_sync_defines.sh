#!/usr/bin/env bash
# Tests for check_sync_defines.sh.
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/check_sync_defines.sh"
url="https://abcdefghijklmnopqrst.supabase.co"
key="sb_publishable_x"
failures=0

# run <what> <passes|fails> <url> <key>
run() {
  local output status=passes
  output="$(SUPABASE_URL="$3" SUPABASE_PUBLISHABLE_KEY="$4" bash "$script" 2>&1)" || status=fails
  if [ "$status" != "$2" ]; then
    echo "FAIL: $1: it $status, output: $output"
    failures=$((failures + 1))
  elif [ "$2" = fails ] && [ "$(printf '%s\n' "$output" | grep -c '^::error::')" != 1 ]; then
    echo "FAIL: $1: not one clear line: $output"
    failures=$((failures + 1))
  elif { [ -n "$3" ] && [[ "$output" == *"$3"* ]]; } || { [ -n "$4" ] && [[ "$output" == *"$4"* ]]; }; then
    echo "FAIL: $1: the value is in the output"
    failures=$((failures + 1))
  fi
}

run "a project and its publishable key" passes "$url" "$key"
run "no address" fails "" "$key"
run "no key" fails "$url" ""
run "a slash at the end" fails "$url/" "$key"
run "no encryption" fails "http://abcdefghijklmnopqrst.supabase.co" "$key"
run "a line break at the end" fails "$url"$'\n' "$key"
run "another host" fails "https://abcdefghijklmnopqrst.supabase.co.example.com" "$key"
run "the secret key" fails "$url" "sb_secret_x"
run "a legacy key" fails "$url" "eyJx"
run "two keys" fails "$url" "$key sb_secret_x"
run "only the start of a key" fails "$url" "sb_publishable_"

[ "$failures" = 0 ] || exit 1
echo "check_sync_defines: all tests passed"
