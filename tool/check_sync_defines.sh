#!/usr/bin/env bash
# Succeeds only if SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY may go into a
# public build: the address of a hosted project and its publishable key. The
# secret key reads everybody's records, so it must never get into one.
set -euo pipefail

die() {
  # Not the value: it could be the secret key.
  echo "::error::$1"
  exit 1
}

[[ "${SUPABASE_URL:-}" =~ ^https://[a-z]{20}\.supabase\.co$ ]] ||
  die "SUPABASE_URL is not https://<project>.supabase.co, without a slash at the end"
[[ "${SUPABASE_PUBLISHABLE_KEY:-}" =~ ^sb_publishable_[A-Za-z0-9_-]+$ ]] ||
  die "SUPABASE_PUBLISHABLE_KEY is not a publishable key, the kind that starts with sb_publishable"
