#!/usr/bin/env bash
# Tests the sync functions of supabase/migrations.
#
# Without DATABASE_URL it makes a Postgres cluster of its own in a temporary
# directory, reachable only through a socket in there, and removes it at the
# end. PG_BINDIR picks the Postgres to use.
#
# With DATABASE_URL (as `postgres`, with the migrations applied, such as the one
# `supabase start` prints) it runs the tests there. They leave nothing behind.
#
# With --contract it runs the Dart server contract against the functions there
# (test/server/contract_test.dart, with psql in place of the API) instead of the
# tests in supabase/tests. That needs Flutter.
#
# Usage: tool/test_server.sh [--contract]
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tests="$root/supabase/tests"
contract=""
case "${1:-}" in
  "") ;;
  --contract) contract=1 ;;
  *)
    echo "usage: tool/test_server.sh [--contract]" >&2
    exit 2
    ;;
esac
# macOS refuses to start Postgres without a locale.
export LC_ALL=C PGCLIENTENCODING=UTF8 PGCONNECT_TIMEOUT=10

# Under /tmp, as a socket's path may only be about 100 characters long.
work="$(mktemp -d /tmp/melfi-pg.XXXXXX)"
bin=""
db=""
user=""
jobs_running=()

die() {
  echo "test_server: $1" >&2
  exit 1
}

sql() { psql_in "$db" "$@"; }

psql_in() {
  local target="$1"
  shift
  # -w: never ask for a password. The parallel sessions would all ask at once.
  "${bin:+$bin/}psql" -X -q -w -v ON_ERROR_STOP=1 "$@" -d "$target"
}

cleanup() {
  local status=$?
  trap - EXIT
  set +e
  for job in ${jobs_running[@]+"${jobs_running[@]}"}; do kill "$job" 2>/dev/null; done
  # The parallel sessions commit, so their user has to be removed.
  if [ -n "$user" ]; then
    sql -c "delete from auth.users where id = '$user'" >/dev/null 2>&1 ||
      echo "test_server: could not remove the test user $user" >&2
  fi
  if [ -f "$work/data/postmaster.pid" ]; then
    "$bin/pg_ctl" stop -D "$work/data" -m immediate -s
  fi
  rm -rf "$work"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Version 17 first: it is what Supabase runs.
find_postgres() {
  local dir
  for dir in "${PG_BINDIR:-}" \
    /opt/homebrew/opt/postgresql@17/bin /usr/local/opt/postgresql@17/bin /usr/lib/postgresql/17/bin \
    /opt/homebrew/opt/postgresql@18/bin /usr/local/opt/postgresql@18/bin /usr/lib/postgresql/18/bin \
    "$(pg_config --bindir 2>/dev/null || true)" /usr/lib/postgresql/16/bin; do
    if [ -n "$dir" ] && [ -x "$dir/initdb" ] && [ -x "$dir/pg_ctl" ] && [ -x "$dir/psql" ]; then
      echo "$dir"
      return
    fi
  done
  return 1
}

start_cluster() {
  bin="$(find_postgres)" || die "no Postgres found; set PG_BINDIR or DATABASE_URL"
  # Nothing of the caller's may point at another server.
  unset PGHOST PGHOSTADDR PGPORT PGUSER PGDATABASE PGPASSWORD PGSERVICE PGOPTIONS PGDATA
  "$bin/initdb" -D "$work/data" -U supabase_admin -A trust -E UTF8 --no-sync >"$work/initdb.log" 2>&1 ||
    die "initdb failed: $(cat "$work/initdb.log")"
  # No TCP port at all: the socket in our own directory cannot clash.
  "$bin/pg_ctl" start -D "$work/data" -w -s -l "$work/server.log" \
    -o "-c listen_addresses='' -c unix_socket_directories='$work' -c fsync=off" ||
    die "Postgres did not start: $(cat "$work/server.log")"
  db="host=$work dbname=postgres user=postgres"
  psql_in "host=$work dbname=postgres user=supabase_admin" -f "$tests/00_auth_stub.sql"
  # As `postgres`, like on Supabase. The daily job needs pg_cron, which a plain
  # Postgres does not have.
  sql -1 -f "$root/supabase/migrations/20261222000001_sync.sql"
}

# One session of a signed-in user, in the background. It waits for the account's
# first set, so that all of them begin together, and then runs the given lines.
session() {
  local name="$1" body="$2"
  sql >"$work/$name.log" 2>&1 <<SQL &
\\o /dev/null
select pg_advisory_lock_shared(hashtext('melfi'), hashtext('$user'));
set request.jwt.claims = '{"sub": "$user", "amr": [{"method": "otp"}]}';
set role authenticated;
do \$\$
declare
  c_end constant timestamptz := clock_timestamp() + interval '20 seconds';
  v_seen text[] := '{}';
  v_cursor bigint := 0;
  v_page jsonb;
begin
  while (public.sync_pull(4, 0, 1) ->> 'epoch')::int = 0 loop
    if clock_timestamp() > c_end then raise exception 'the first set never came'; end if;
    perform pg_sleep(0.005);
  end loop;
  commit;
  $body
end \$\$;
select pg_advisory_unlock_shared(hashtext('melfi'), hashtext('$user'));
SQL
  jobs_running+=("$!")
}

# Two devices push at the same time while a third one reads.
test_parallel_pushes() {
  local device job failed=0
  user="$(sql -At -c 'insert into auth.users (id) values (gen_random_uuid()) returning id')"
  for device in one two; do
    session "$device" "
  for i in 1..100 loop
    v_page := public.sync_push(1, '$device', 4, 0, jsonb_build_array(jsonb_build_object(
      'kind', 'movements', 'id', '$device-' || i, 'data', '{}'::jsonb, 'changedAt', 0,
      'version', i)));
    if v_page #>> '{results,0,outcome}' is distinct from 'accepted' then
      raise exception 'push % answered %', i, v_page;
    end if;
    commit;
    perform pg_sleep(0.001);
  end loop;"
  done
  session reader "
  while v_cursor < 200 loop
    if clock_timestamp() > c_end then raise exception 'stuck at number %', v_cursor; end if;
    v_page := public.sync_pull(4, v_cursor, 7);
    v_cursor := (v_page ->> 'cursor')::bigint;
    v_seen := v_seen || array(select r ->> 'id' from jsonb_array_elements(v_page -> 'records') r);
    commit;
  end loop;
  if (select count(distinct id) from unnest(v_seen) id) <> 200 then
    raise exception 'the reader missed records: % of 200', cardinality(v_seen);
  end if;"

  sql <<SQL
do \$\$
declare
  c_end constant timestamptz := clock_timestamp() + interval '15 seconds';
begin
  -- By a lock that each of them holds: a pooler passes no application name on.
  while (select count(*) from pg_locks where locktype = 'advisory' and granted
    and classid = (hashtext('melfi')::bigint & 4294967295)::oid
    and objid = (hashtext('$user')::bigint & 4294967295)::oid) < 3 loop
    if clock_timestamp() > c_end then raise exception 'the sessions did not start'; end if;
    perform pg_sleep(0.005);
  end loop;
end \$\$;
begin;
set local request.jwt.claims = '{"sub": "$user", "amr": [{"method": "otp"}]}';
set local role authenticated;
do \$\$ begin
  perform public.sync_replace_start(0, 0, 4);
  perform public.sync_replace_commit(1, 0);
end \$\$;
commit;
SQL

  for job in "${jobs_running[@]}"; do wait "$job" || failed=1; done
  jobs_running=()
  if [ "$failed" -ne 0 ]; then
    cat "$work"/{one,two,reader}.log >&2
    die "a parallel session failed"
  fi

  sql <<SQL
do \$\$ begin
  assert (select count(*) = 200 and count(distinct no) = 200 and max(no) = 200
    from public.sync_records where user_id = '$user'), '200 different numbers';
  assert (select max(no) filter (where device = 'one') > min(no) filter (where device = 'two')
    and max(no) filter (where device = 'two') > min(no) filter (where device = 'one')
    from public.sync_records where user_id = '$user'), 'the sessions really overlapped';
end \$\$;
SQL
  echo "parallel pushes: passed"
}

if [ -n "${DATABASE_URL:-}" ]; then
  command -v psql >/dev/null || die "psql is not on the PATH"
  db="$DATABASE_URL"
  sql -c "select 1" >/dev/null || die "cannot connect; the password belongs in DATABASE_URL or PGPASSWORD"
else
  start_cluster
fi

if [ -n "$contract" ]; then
  command -v flutter >/dev/null || die "flutter is not on the PATH"
  # The HTTP variables would take the test past the database made here.
  (cd "$root" && env -u SUPABASE_URL -u SUPABASE_KEY -u SUPABASE_SERVICE_KEY \
    MELFI_PSQL="${bin:+$bin/}psql" \
    MELFI_TEST_DB="$db" flutter test test/server/contract_test.dart)
else
  sql -f "$tests/sync_test.sql"
  test_parallel_pushes
fi
echo "test_server: all passed"
