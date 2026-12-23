#!/usr/bin/env bash
# Succeeds only if the sync server answers, takes the publishable key and has
# the sync functions. Without a session it has to refuse the call for missing
# rights, which only a function that exists can do.
set -euo pipefail

die() {
  echo "::error::$1"
  exit 1
}

answer="$(curl --silent --show-error --retry "${RETRIES:-3}" --max-time 20 \
  --write-out '\n%{http_code}' -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H 'Content-Type: application/json' -d '{"p_schema": 4, "p_after": 0, "p_limit": 1}' \
  "$SUPABASE_URL/rest/v1/rpc/sync_pull")" ||
  die "The sync server cannot be reached. Is the project paused? See docs/sync-server.md"
status="${answer##*$'\n'}"

case "$status:$answer" in
  *'"42501"'*) echo "The sync server is ready" ;;
  404:*) die "The sync server has no sync functions (404). Push the migrations, see docs/sync-server.md" ;;
  401:* | 403:*) die "The sync server refuses the key ($status). Is it the key of this project?" ;;
  200:*) die "The sync server lets anyone call the sync functions. Do not release" ;;
  *) die "The sync server answers $status. Is the project paused? See docs/sync-server.md" ;;
esac
