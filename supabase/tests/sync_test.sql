-- The rules of the sync functions. tool/test_server.sh runs this file as
-- `postgres`, and the parallel cases itself. Everything is rolled back.
\set ON_ERROR_STOP 1
\set QUIET 1
begin;
set local client_min_messages = warning;

do $$ begin
  begin
    assert false;
  exception when assert_failure then return;
  end;
  raise exception 'plpgsql.check_asserts is off, these tests would check nothing';
end $$;

-- Helpers --------------------------------------------------------------------

create function pg_temp.ms() returns bigint language sql volatile as $$
  select floor(extract(epoch from clock_timestamp()) * 1000)::bigint
$$;

-- What the API says about a user who signed in, by default with a code.
create function pg_temp.sign_in(p_user uuid, p_method text default 'otp') returns void
language sql as $$
  select set_config('request.jwt.claims', case when p_user is null then '' else
    jsonb_build_object('sub', p_user, 'amr', jsonb_build_array(
      jsonb_build_object('method', p_method, 'timestamp', 1)))::text end, true)
$$;

-- Runs a query the way the API does, for a signed-in user.
create function pg_temp.call(p_user uuid, p_query text) returns jsonb
language plpgsql as $$
declare
  v_result jsonb;
begin
  perform pg_temp.sign_in(p_user);
  set local role authenticated;
  execute 'select ' || p_query into v_result;
  reset role;
  return v_result;
end $$;

-- The error code a query fails with as `p_role`, or null when it succeeds.
create function pg_temp.fails(p_role text, p_user uuid, p_query text)
returns text language plpgsql as $$
begin
  perform pg_temp.sign_in(p_user);
  begin
    perform set_config('role', p_role, true);
    execute p_query;
  exception when others then
    return sqlstate;
  end;
  reset role;
  return null;
end $$;

-- Every record made here is a newer change than those before, unless its
-- version is given.
create temp sequence changes;

create function pg_temp.rec(
  p_kind text, p_id text, p_data jsonb, p_changed bigint, p_base bigint default null,
  p_version bigint default null
) returns jsonb language sql as $$
  select jsonb_build_object('kind', p_kind, 'id', p_id, 'data', p_data,
    'changedAt', p_changed, 'baseNo', p_base,
    'version', coalesce(p_version, nextval('pg_temp.changes')))
$$;

-- `p_ago` is how many milliseconds ago the record changed, by the server's time.
create function pg_temp.mov(
  p_id text, p_data jsonb, p_ago bigint default 0, p_base bigint default null,
  p_version bigint default null
) returns jsonb language sql as $$
  select pg_temp.rec('movements', p_id, p_data, pg_temp.ms() - p_ago, p_base, p_version)
$$;

create function pg_temp.push(
  p_user uuid, p_device text, p_records jsonb,
  p_epoch bigint default 1, p_schema int default 4, p_now bigint default null
) returns jsonb language sql as $$
  select pg_temp.call(p_user, format('public.sync_push(%s, %L, %s, %s, %L)',
    p_epoch, p_device, p_schema, coalesce(p_now, pg_temp.ms()), p_records))
$$;

-- The result of pushing one record.
create function pg_temp.push1(
  p_user uuid, p_device text, p_record jsonb, p_now bigint default null
) returns jsonb language sql as $$
  select pg_temp.push(p_user, p_device, jsonb_build_array(p_record),
    p_now => p_now) -> 'results' -> 0
$$;

create function pg_temp.pull(
  p_user uuid, p_after bigint default 0, p_limit int default 500, p_schema int default 4
) returns jsonb language sql as $$
  select pg_temp.call(p_user,
    format('public.sync_pull(%s, %s, %s)', p_schema, p_after, p_limit))
$$;

-- One record as every device sees it, or null.
create function pg_temp.seen(p_user uuid, p_id text) returns jsonb language sql as $$
  select r from jsonb_array_elements(pg_temp.pull(p_user) -> 'records') r
  where r ->> 'id' = p_id
$$;

create function pg_temp.start(
  p_user uuid, p_epoch bigint, p_last bigint, p_schema int default 4
) returns jsonb language sql as $$
  select pg_temp.call(p_user,
    format('public.sync_replace_start(%s, %s, %s)', p_epoch, p_last, p_schema))
$$;

create function pg_temp.add(
  p_user uuid, p_replacement bigint, p_first bigint, p_records jsonb, p_now bigint default null
) returns jsonb language sql as $$
  select pg_temp.call(p_user, format('public.sync_replace_add(%s, %L, %s, %s, %L)',
    p_replacement, 'device', coalesce(p_now, pg_temp.ms()), p_first, p_records))
$$;

create function pg_temp.commit(p_user uuid, p_replacement bigint, p_count int)
returns jsonb language sql as $$
  select pg_temp.call(p_user,
    format('public.sync_replace_commit(%s, %s)', p_replacement, p_count))
$$;

create function pg_temp.lost(p_user uuid) returns jsonb language sql as $$
  select pg_temp.call(p_user, 'public.sync_overwritten_list()') -> 'versions'
$$;

create function pg_temp.new_user(p_with_set boolean default true) returns uuid
language plpgsql as $$
declare
  v_user uuid := gen_random_uuid();
begin
  insert into auth.users (id) values (v_user);
  if p_with_set then
    assert pg_temp.start(v_user, 0, 0) = '{"replacement": 1}', 'the first set opens';
    assert pg_temp.commit(v_user, 1, 0) = '{"ok": true}', 'the first set commits';
  end if;
  return v_user;
end $$;

create function pg_temp.bytes(p_user uuid, p_epoch bigint default 1)
returns bigint language sql as $$
  select coalesce(sum(octet_length(data::text)), 0) from public.sync_records
  where user_id = p_user and epoch = p_epoch
$$;

-- Fills a set with cards whose data takes exactly `p_bytes` in all. Numbered
-- from 1001, to leave the first numbers free.
create function pg_temp.fill(p_user uuid, p_bytes int, p_epoch bigint default 1)
returns void language plpgsql as $$
begin
  insert into public.sync_records
      (user_id, epoch, kind, id, data, changed_at, device, version, no)
    -- {"n": ""} is 9 bytes as Postgres writes it.
    select p_user, p_epoch, 'cards', 'fill' || n,
      jsonb_build_object('n', repeat('x', least(30000, p_bytes - 30000 * (n - 1)) - 9)),
      0, 'd', 1, 1000 + n
    from generate_series(1, ceil(p_bytes / 30000.0)::int) n;
  if p_epoch = 1 then
    update public.sync_accounts set last_no = 2000 where user_id = p_user;
  end if;
  assert pg_temp.bytes(p_user, p_epoch) = p_bytes, 'the set is as large as asked for';
end $$;

-- Every row a user has in any table.
create function pg_temp.rows_of(p_user uuid) returns bigint language sql as $$
  select (select count(*) from auth.users where id = p_user)
    + (select count(*) from public.sync_accounts where user_id = p_user)
    + (select count(*) from public.sync_records where user_id = p_user)
    + (select count(*) from public.sync_replacements where user_id = p_user)
    + (select count(*) from public.sync_overwritten where user_id = p_user)
$$;

-- Access ---------------------------------------------------------------------

-- Every call a client can make, with valid parameters.
create temp table calls (query text);
insert into calls values
  ('public.sync_push(1, ''d'', 4, 0, ''[]'')'),
  ('public.sync_pull(4, 0, 500)'),
  ('public.sync_replace_start(0, 0, 4)'),
  ('public.sync_replace_add(1, ''d'', 0, 1, ''[]'')'),
  ('public.sync_replace_commit(1, 0)'),
  ('public.sync_overwritten_list()'),
  ('public.sync_delete_account()');

do $$
declare
  u uuid := pg_temp.new_user();
  v_query text;
  v_table text;
  v_role text;
  v_write text;
begin
  assert (select count(*) from calls) + 1 = (
    select count(*) from pg_proc
    where pronamespace = 'public'::regnamespace and proname like 'sync\_%'
  ), 'every function is in the list, or is sync_cleanup';

  for v_query in select query from calls loop
    assert pg_temp.fails('anon', null, 'select ' || v_query) = '42501',
      'anon is refused: ' || v_query;
    assert pg_temp.fails('anon', u, 'select ' || v_query) = '42501',
      'anon with a user is refused: ' || v_query;
    assert pg_temp.call(null, v_query) = '{"error": "signed_out"}',
      'no user is signed out: ' || v_query;
    assert pg_temp.call(gen_random_uuid(), v_query) = '{"error": "signed_out"}',
      'an unknown user is signed out: ' || v_query;
  end loop;

  foreach v_role in array array['anon', 'authenticated', 'service_role'] loop
    assert pg_temp.fails(v_role, u, 'select public.sync_cleanup()') = '42501',
      v_role || ' may not clean up';
    foreach v_table in array array[
      'sync_accounts', 'sync_records', 'sync_replacements', 'sync_overwritten'
    ] loop
      foreach v_write in array array[
        'select * from public.%I',
        'insert into public.%I (user_id) values (gen_random_uuid())',
        'update public.%I set user_id = user_id',
        'delete from public.%I',
        'truncate public.%I'
      ] loop
        assert pg_temp.fails(v_role, u, format(v_write, v_table)) = '42501',
          format('%s is refused: ' || v_write, v_role, v_table);
      end loop;
    end loop;
  end loop;
end $$;

do $$ begin
  assert not exists (
    select from pg_proc
    where pronamespace = 'public'::regnamespace and proname like 'sync\_%'
      and not (prosecdef and proconfig @> array['search_path=""'])
  ), 'every function is security definer with an empty search_path';
  assert (
    select count(*) = 4 and bool_and(relrowsecurity) from pg_class
    where relnamespace = 'public'::regnamespace and relkind = 'r' and relname like 'sync\_%'
  ), 'every table has row level security';
  assert not exists (
    select from pg_policy p join pg_class c on c.oid = p.polrelid
    where c.relname like 'sync\_%'
  ), 'no policy opens a table';
  assert not has_schema_privilege('authenticated', 'private', 'usage')
    and not has_schema_privilege('anon', 'private', 'usage'),
    'the helpers are out of reach';
  assert not exists (
    select from pg_proc f, unnest(array['anon', 'authenticated', 'service_role']) r
    where f.pronamespace = 'private'::regnamespace and f.proname like 'sync\_%'
      and has_function_privilege(r, f.oid, 'execute')
  ), 'no client role may run a helper';
end $$;

-- Another user sees and changes nothing.
do $$
declare
  a uuid := pg_temp.new_user();
  b uuid := pg_temp.new_user();
  v_open bigint;
  v_before jsonb;
begin
  perform pg_temp.push1(a, 'a1', pg_temp.mov('m', '{"note": "a"}', 60000));
  perform pg_temp.push1(a, 'a2', pg_temp.mov('m', '{"note": "later"}'));
  assert jsonb_array_length(pg_temp.lost(a)) = 1, 'A has an overwritten version';
  v_before := pg_temp.pull(a);

  assert pg_temp.pull(b) = '{"epoch": 1, "records": [], "cursor": 0, "more": false, "total": 0}',
    'B pulls none of A''s records';
  assert pg_temp.lost(b) = '[]', 'B lists none of A''s versions';

  -- The same kind, id, device and number, in B's own account.
  assert pg_temp.push1(b, 'a2', pg_temp.mov('m', '{"note": "b"}', 0, 2))
    = '{"outcome": "accepted", "no": 1}', 'B''s record is a new one';
  assert pg_temp.pull(a) = v_before, 'A''s record is untouched';

  -- Started twice, for a number that B never had.
  perform pg_temp.start(a, 1, 2);
  v_open := (pg_temp.start(a, 1, 2) ->> 'replacement')::bigint;
  assert v_open = 3, 'A has replacement 3 open';
  assert pg_temp.add(b, v_open, 1, jsonb_build_array(pg_temp.mov('x', '{}')))
    = '{"error": "changed"}', 'B cannot add to it';
  assert pg_temp.commit(b, v_open, 0) = '{"error": "changed"}', 'B cannot commit it';
  assert (select count(*) from public.sync_records where user_id = a and epoch = v_open) = 0,
    'nothing reached A''s replacement';

  assert pg_temp.call(b, 'public.sync_delete_account()') = '{"ok": true}', 'B leaves';
  assert pg_temp.pull(a) = v_before, 'A stays';
  assert pg_temp.commit(a, v_open, 0) = '{"ok": true}', 'A''s replacement stays open';
end $$;

-- push -----------------------------------------------------------------------

-- Rule 1: size and number of records.
do $$
declare
  u uuid := pg_temp.new_user();
  -- {"n":""} is 8 bytes as compact JSON, and "é" is 2.
  v_fits jsonb := jsonb_build_object('n', repeat('é', 16380));
  v_large jsonb := jsonb_build_object('n', repeat('é', 16380) || 'x');
  -- {"m":[1,{"a":2}],"n":""} is 24 bytes; Postgres would write it with spaces.
  v_nested jsonb := jsonb_build_object('n', repeat('x', 32768 - 24), 'm', '[1, {"a": 2}]'::jsonb);
  v_result jsonb;
begin
  assert pg_temp.push1(u, 'd', pg_temp.mov('fits', v_fits)) ->> 'outcome' = 'accepted',
    '32,768 bytes fit';
  assert pg_temp.push1(u, 'd', pg_temp.mov('large', v_large))
    = '{"outcome": "tooLarge", "no": null}', 'one byte more does not';
  assert octet_length(replace(replace(v_nested::text, ': ', ':'), ', ', ',')) = 32768,
    'the nested record is as large as it may be';
  assert pg_temp.push1(u, 'd', pg_temp.mov('nested', v_nested)) ->> 'outcome' = 'accepted',
    'spaces Postgres adds do not count';
  assert pg_temp.push1(u, 'd', pg_temp.mov('nested', v_nested || '{"m": [1, {"a": 22}]}'))
    ->> 'outcome' = 'tooLarge', 'one byte more in the nested part does not fit';
  assert pg_temp.seen(u, 'large') is null, 'a large record is not stored';

  insert into public.sync_records
      (user_id, epoch, kind, id, data, changed_at, device, version, no)
    select u, 1, 'cards', 'c' || n, '{}', 0, 'd', 1, n from generate_series(3, 19999) n;
  update public.sync_accounts set last_no = 19999 where user_id = u;
  v_result := pg_temp.push(u, 'd', jsonb_build_array(
    pg_temp.mov('last', '{"a": 1}'), pg_temp.mov('over', '{"a": 1}'), pg_temp.mov('last', '{"a": 2}')));
  assert v_result -> 'results' = '[
    {"outcome": "accepted", "no": 20000},
    {"outcome": "full", "no": null},
    {"outcome": "accepted", "no": 20001}
  ]', '20,000 records fit, one more does not, and a known one still changes';
  assert pg_temp.seen(u, 'over') is null, 'a refused record is not stored';
end $$;

-- Anyone can give an address that is not theirs a password at Supabase, so a
-- session that began with one opens nothing.
do $$
declare
  u uuid := pg_temp.new_user();
  v_query text;
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{}'));
  foreach v_query in array array[
    'public.sync_push(1, ''a'', 4, 0, ''[]'')', 'public.sync_pull(4, 0, 10)',
    'public.sync_replace_start(1, 1, 4)', 'public.sync_overwritten_list()',
    'public.sync_delete_account()']
  loop
    perform pg_temp.sign_in(u, 'password');
    set local role authenticated;
    execute 'select ' || v_query into v_query;
    reset role;
    assert v_query::jsonb = '{"error": "signed_out"}', 'a password is no way in';
    -- A session without the field is none that the app made.
    perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, true);
    set local role authenticated;
    assert public.sync_pull(4, 0, 10) = '{"error": "signed_out"}', 'nor is an unknown way';
    reset role;
  end loop;
  assert pg_temp.seen(u, 'm') is not null, 'with a code it is all there';
end $$;

-- Rule 1: the bytes of all records together, 16,777,216 at most.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  perform pg_temp.fill(u, 16777216 - 100);
  -- {"n": ""} is 9 bytes as Postgres writes it, {"a": 1} is 8.
  assert jsonb_path_query_array(pg_temp.push(u, 'a', jsonb_build_array(
    pg_temp.mov('over', jsonb_build_object('n', repeat('x', 101 - 9))),
    pg_temp.mov('small', '{"a": 1}'),
    pg_temp.mov('over', jsonb_build_object('n', repeat('x', 93 - 9))),
    pg_temp.mov('m', jsonb_build_object('n', repeat('x', 92 - 9))),
    pg_temp.mov('none', '{}'))), '$.results[*].outcome')
    = '["full", "accepted", "full", "accepted", "full"]',
    'what passes the limit is full, and a smaller one after it still fits';
  assert pg_temp.bytes(u) = 16777216, 'the set may take all of it';
  assert not exists (select from public.sync_records
    where user_id = u and id in ('over', 'none')), 'a refused record is not stored';
end $$;

-- Rule 1: changes in a set at the limit.
do $$
declare
  u uuid := pg_temp.new_user();
  v_old jsonb := jsonb_build_object('n', repeat('a', 91), 'deleted_at', null);
  v_result jsonb;
begin
  perform pg_temp.fill(u, 16777216 - octet_length(v_old::text));
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', v_old, 60000, p_version => 1))
    ->> 'outcome' = 'accepted', 'the set is at the limit';

  v_result := pg_temp.push1(u, 'a', pg_temp.mov('m',
    v_old || jsonb_build_object('n', repeat('b', 92)), 60000, p_version => 2));
  assert v_result = '{"outcome": "full", "no": null}', 'a larger version does not fit';
  assert (select data = v_old and version = 1 from public.sync_records
    where user_id = u and id = 'm'), 'and the stored one stays';
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', v_old, 60000, p_version => 1))
    ->> 'outcome' = 'accepted', 'a repeated push is still accepted';

  -- Conflicts: only a version that would be stored needs room.
  assert pg_temp.push1(u, 'b', pg_temp.mov('m',
    v_old || jsonb_build_object('n', repeat('c', 92)))) ->> 'outcome' = 'full',
    'one that would win does not fit';
  assert pg_temp.lost(u) = '[]', 'so nothing was overwritten';
  assert pg_temp.push1(u, 'b', pg_temp.mov('m',
    v_old || jsonb_build_object('n', repeat('c', 92)), 120000)) ->> 'outcome' = 'lost',
    'one that loses is not refused for its size';

  v_old := v_old || jsonb_build_object('n', repeat('b', 91));
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', v_old, 60000, p_version => 3))
    ->> 'outcome' = 'accepted', 'a version of the same size fits';
  v_old := v_old || jsonb_build_object('n', repeat('b', 81));
  assert pg_temp.push(u, 'a', jsonb_build_array(
    pg_temp.mov('m', v_old, 60000, p_version => 4),
    pg_temp.mov('ten', '{"a": 100}'), pg_temp.mov('none', '{}')))
    @> '{"results": [{"outcome": "accepted"}, {"outcome": "full"}]}'
    and pg_temp.bytes(u) = 16777216, 'a smaller one makes room for the next record';
end $$;

-- Rule 1: a deletion in a set at the limit adds a time, 64 bytes at most.
do $$
declare
  u uuid := pg_temp.new_user();
  v_old jsonb := '{"n": "", "deleted_at": null}';
  -- 13 digits in place of null are 9 bytes more.
  v_gone jsonb := '{"n": "", "deleted_at": 1700000000000}';
begin
  perform pg_temp.fill(u, 16777216 - 2 * octet_length(v_old::text));
  perform pg_temp.push(u, 'a', jsonb_build_array(
    pg_temp.mov('m', v_old), pg_temp.mov('k', v_old)));
  assert pg_temp.bytes(u) = 16777216, 'the set is at the limit';

  assert pg_temp.push1(u, 'a', pg_temp.mov('m',
    v_gone || jsonb_build_object('n', repeat('x', 64 - 9 + 1)))) ->> 'outcome' = 'full',
    'a deletion with 65 bytes more does not fit';
  assert pg_temp.push1(u, 'a', pg_temp.mov('m',
    v_gone || jsonb_build_object('n', repeat('x', 64 - 9)))) ->> 'outcome' = 'accepted',
    'one with 64 bytes more does';
  assert pg_temp.push1(u, 'a', pg_temp.mov('m',
    v_gone || jsonb_build_object('n', repeat('x', 64 - 9 + 1)))) ->> 'outcome' = 'full',
    'a deleted record does not grow again';
  assert pg_temp.push1(u, 'a', pg_temp.mov('k', v_gone)) ->> 'outcome' = 'accepted',
    'another deletion still fits above the limit';
  assert pg_temp.push1(u, 'a', pg_temp.mov('new', v_gone)) ->> 'outcome' = 'full',
    'a new record that is deleted already is no deletion';
  assert pg_temp.push1(u, 'a', pg_temp.mov('k', v_old)) ->> 'outcome' = 'accepted',
    'bringing a record back takes nothing';
end $$;

-- A purchase takes its installments with it, and each of them gets the time.
do $$
declare
  u uuid := pg_temp.new_user();
  v_old jsonb := jsonb_build_object('deleted_at', null, 'movements', (
    select jsonb_agg(jsonb_build_object('no', n, 'deleted_at', null)) from generate_series(1, 36) n));
  v_gone jsonb := jsonb_build_object('deleted_at', 1700000000, 'movements', (
    select jsonb_agg(jsonb_build_object('no', n, 'deleted_at', 1700000000))
    from generate_series(1, 36) n));
begin
  perform pg_temp.fill(u, 16777216 - octet_length(v_old::text));
  perform pg_temp.push1(u, 'a', pg_temp.rec('installment_purchases', 'p', v_old, 0));
  assert pg_temp.bytes(u) = 16777216, 'the set is at the limit';
  assert pg_temp.push1(u, 'a', pg_temp.rec('installment_purchases', 'p', v_gone, 0))
    ->> 'outcome' = 'accepted', 'a purchase of 36 installments can be deleted';
end $$;

-- Deleting and bringing back in turns would add up, so that ends as well: at 64
-- bytes above the limit for each of 20,000 records.
do $$
declare
  u uuid := pg_temp.new_user();
  v_old jsonb := '{"deleted_at": null}';
  v_gone jsonb := '{"deleted_at": 1700000000000}';
begin
  perform pg_temp.fill(u, 18057216 - 2 * octet_length(v_old::text) - 9);
  insert into public.sync_records
      (user_id, epoch, kind, id, data, changed_at, device, version, no)
    values (u, 1, 'movements', 'm', v_old, 0, 'd', 1, 1), (u, 1, 'movements', 'k', v_old, 0, 'd', 1, 2);
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', v_gone)) ->> 'outcome' = 'accepted'
    and pg_temp.bytes(u) = 18057216, 'deletions may take the set this far';
  assert pg_temp.push1(u, 'a', pg_temp.mov('k', v_gone)) ->> 'outcome' = 'full',
    'and no further';
end $$;

-- Rule 2: the device's clock.
do $$
declare
  u uuid := pg_temp.new_user();
  c_day constant bigint := 86400000;
  v_time bigint;
begin
  -- Two days ahead, changed one minute ago.
  perform pg_temp.push1(u, 'fast',
    pg_temp.mov('m', '{"note": "fast"}', 60000 - 2 * c_day), pg_temp.ms() + 2 * c_day);
  v_time := (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint;
  assert abs(pg_temp.ms() - 60000 - v_time) < 5000, 'the time is shifted';
  assert pg_temp.push1(u, 'right', pg_temp.mov('m', '{"note": "right"}', 30000))
    ->> 'outcome' = 'accepted', 'a fast clock does not win over a later change';

  -- Two days behind, changed just now.
  assert pg_temp.push1(u, 'slow',
    pg_temp.mov('m', '{"note": "slow"}', 2 * c_day), pg_temp.ms() - 2 * c_day)
    ->> 'outcome' = 'accepted', 'a slow clock does not lose';

  -- A time after the device's own now, and numbers no clock gives.
  perform pg_temp.push1(u, 'd', pg_temp.mov('future', '{}', -5 * c_day));
  perform pg_temp.push1(u, 'd', pg_temp.rec('movements', 'huge', '{}', 9223372036854775807),
    -9223372036854775807);
  perform pg_temp.push1(u, 'd', pg_temp.rec('movements', 'tiny', '{}', -9223372036854775807),
    9223372036854775807);
  assert (select max(changed_at) <= pg_temp.ms() and min(changed_at) >= 0
    from public.sync_records where user_id = u), 'no time is in the future';
end $$;

-- Rules 3 to 5, and the numbers.
do $$
declare
  u uuid := pg_temp.new_user();
  v_time bigint;
begin
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "1"}', 1000))
    = '{"outcome": "accepted", "no": 1}', 'a new record is stored';

  -- The same content.
  v_time := (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint;
  assert pg_temp.push1(u, 'b', pg_temp.mov('m',
    '{"note": "1", "updated_at": 9, "generated_through": 8}', 60000))
    = '{"outcome": "accepted", "no": 1}', 'the same content keeps its number';
  assert pg_temp.seen(u, 'm') - 'changedAt' = jsonb_build_object('kind', 'movements',
    'id', 'm', 'data', '{"note": "1"}'::jsonb, 'no', 1), 'and its row';
  assert (select device = 'a' from public.sync_records where user_id = u), 'and its device';
  assert (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint = v_time, 'and its time';

  -- The base is the stored number.
  assert pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "2"}', 0, 1))
    = '{"outcome": "accepted", "no": 2}', 'a change on top of the stored version';
  -- An earlier time does not take the record back in time.
  v_time := (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint;
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "3"}', 3600000, 2))
    = '{"outcome": "accepted", "no": 3}', 'an older time on top of it too';
  assert pg_temp.seen(u, 'm') @> jsonb_build_object('changedAt', v_time, 'no', 3,
    'data', '{"note": "3"}'::jsonb), 'the stored time never goes back';

  -- A lost reply: device a does not know that its version is number 3.
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "4"}', 7200000, 2))
    = '{"outcome": "accepted", "no": 4}', 'a device never conflicts with itself';
  assert pg_temp.lost(u) = '[]', 'none of this was a conflict';
end $$;

-- The same change made twice, and another one in between that arrives last.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "6"}', 180000));
  assert pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "6"}', 60000))
    = '{"outcome": "accepted", "no": 2}', 'the same change made later gets a number';
  assert pg_temp.lost(u) = '[]', 'and is no conflict';
  assert pg_temp.push1(u, 'c', pg_temp.mov('m', '{"note": "7"}', 120000))
    @> '{"outcome": "lost", "no": 2}', 'the one in between loses';
  assert pg_temp.seen(u, 'm') -> 'data' = '{"note": "6"}', 'and is not stored';
  assert pg_temp.lost(u) -> 0 @> '{"data": {"note": "7"}, "winner": {"note": "6"}}',
    'but can be brought back';
end $$;

-- A push repeated after a lost reply, and what only looks like one.
do $$
declare
  u uuid := pg_temp.new_user();
  v_time bigint;
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "1"}', 180000, p_version => 7));
  v_time := (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint;
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "1"}', 100000, p_version => 7))
    = '{"outcome": "accepted", "no": 1}', 'a repeated push keeps its number';
  assert (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint = v_time, 'and its time';
  assert pg_temp.push1(u, 'c', pg_temp.mov('m', '{"note": "2"}', 90000, 1))
    = '{"outcome": "accepted", "no": 2}', 'a change made on it is a normal later edit';
  assert pg_temp.lost(u) = '[]', 'and no conflict';

  perform pg_temp.push1(u, 'a', pg_temp.mov('n', '{"note": "1"}', 180000, p_version => 7));
  assert pg_temp.push1(u, 'b', pg_temp.mov('n', '{"note": "1"}', 120000, p_version => 7))
    ->> 'no' = '4', 'another device repeats nothing';
  assert pg_temp.push1(u, 'b', pg_temp.mov('n', '{"note": "1"}', 240000, p_version => 8))
    ->> 'no' = '5', 'nor does a later change, also by a clock set back';
  assert pg_temp.lost(u) = '[]', 'all of it without a conflict';
end $$;

-- A request that arrives after a later one of its device.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "1"}', 180000, p_version => 1));
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "3"}', 60000, 1, 3));
  assert pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "2"}', 0, 1, 2))
    @> '{"outcome": "lost", "no": 2}', 'the earlier change loses, whatever its time';
  assert pg_temp.seen(u, 'm') -> 'data' = '{"note": "3"}', 'the later one stays';
  assert pg_temp.lost(u) -> 0 @> '{"data": {"note": "2"}, "winner": {"note": "3"}}',
    'and the earlier one is listed';
end $$;

-- The same content inside a purchase, and a kind that shares an id.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  perform pg_temp.push1(u, 'a', pg_temp.rec('installment_purchases', 'p',
    '{"t": 1, "updated_at": 1, "movements": [{"no": 1, "updated_at": 1}, {"no": 2}]}', 60000));
  assert pg_temp.push1(u, 'b', pg_temp.rec('installment_purchases', 'p',
    '{"t": 1, "updated_at": 2, "movements": [{"no": 1, "updated_at": 2}, {"no": 2}]}', 0))
    ->> 'no' = '1', 'times inside movements do not count';
  assert pg_temp.push1(u, 'b', pg_temp.rec('installment_purchases', 'p',
    '{"t": 1, "movements": [{"no": 1}, {"no": 3}]}', pg_temp.ms())) ->> 'no' = '2',
    'another installment does';
  assert pg_temp.push1(u, 'b', pg_temp.rec('cards', 'p', '{"t": 1}', 0)) ->> 'no' = '3',
    'another kind is another record';
end $$;

-- Rule 6: two users' versions.
do $$
declare
  u uuid := pg_temp.new_user();
  v_result jsonb;
  v_old jsonb;
  v_time bigint;
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "a"}', 60000));
  v_old := pg_temp.seen(u, 'm');

  -- An earlier change arrives later.
  v_result := pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "b"}', 120000));
  assert v_result = jsonb_build_object('outcome', 'lost', 'no', 1, 'current', v_old),
    'the earlier change loses and gets the winner';
  assert pg_temp.seen(u, 'm') = v_old, 'the stored version stays';
  assert pg_temp.lost(u) -> 0 @> '{"kind": "movements", "recordId": "m",
    "data": {"note": "b"}, "winner": {"note": "a"}}', 'the loser can be brought back';
  assert abs((pg_temp.lost(u) -> 0 ->> 'lostAt')::bigint - pg_temp.ms()) < 5000
    and (pg_temp.lost(u) -> 0 ->> 'id')::uuid is not null, 'with its time and id';

  -- The reply was lost, so the device asks again.
  assert pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "b"}', 120000)) ->> 'outcome' = 'lost'
    and jsonb_array_length(pg_temp.lost(u)) = 1, 'losing twice is listed once';

  -- A later change, with a base that is not the stored number.
  assert pg_temp.push1(u, 'c', pg_temp.mov('m', '{"note": "c"}', 1000, 77))
    = '{"outcome": "accepted", "no": 2}', 'the later change wins';
  assert pg_temp.seen(u, 'm') -> 'data' = '{"note": "c"}', 'and is stored';
  assert pg_temp.lost(u) -> 0 @> '{"data": {"note": "a"}, "winner": {"note": "c"}}',
    'the version it replaced is listed first';

  -- A tie: both are held back to a stored time in the past.
  v_time := (pg_temp.seen(u, 'm') ->> 'changedAt')::bigint;
  update public.sync_records set changed_at = 0 where user_id = u;
  assert pg_temp.push1(u, 'd', pg_temp.rec('movements', 'm', '{"note": "d"}', -9000000000000000))
    ->> 'outcome' = 'lost', 'a tie goes to the stored version';
end $$;

-- Rule 6: versions a rule wrote.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  -- The user's version wins, whatever the times say.
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "rule", "generated": 1}'));
  assert pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "user", "generated": 0}', 3600000))
    ->> 'outcome' = 'accepted', 'an older version of the user beats a generated one';
  assert pg_temp.push1(u, 'c', pg_temp.mov('m', '{"note": "rule", "generated": 1}'))
    @> '{"outcome": "lost", "no": 2, "current": {"data": {"note": "user"}}}',
    'a later generated one does not beat it';

  -- Between two generated ones the first stays.
  perform pg_temp.push1(u, 'a', pg_temp.mov('g', '{"note": "1", "generated": 1}', 60000));
  assert pg_temp.push1(u, 'b', pg_temp.mov('g', '{"note": "2", "generated": 1}'))
    ->> 'outcome' = 'lost', 'the stored generated version stays';
  assert pg_temp.lost(u) = '[]', 'generated versions are never listed';
end $$;

-- One record twice in a push, and the order of the results.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  assert pg_temp.push(u, 'a', jsonb_build_array(
    pg_temp.mov('m', '{"note": "1"}'), pg_temp.mov('n', '{}'),
    pg_temp.mov('m', '{"note": "2"}', p_version => 9000),
    pg_temp.mov('m', '{"note": "2"}', p_version => 9000)))
    = '{"results": [{"outcome": "accepted", "no": 1}, {"outcome": "accepted", "no": 2},
      {"outcome": "accepted", "no": 3}, {"outcome": "accepted", "no": 3}]}',
    'each takes its turn';
  assert (pg_temp.pull(u) ->> 'cursor')::int = 3 and pg_temp.lost(u) = '[]', 'the last one stays';
  assert pg_temp.push(u, 'a', '[]') = '{"results": []}', 'an empty push is fine';
end $$;

-- At most 500 overwritten versions, the newest.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "a"}'));
  for i in 1..3 loop
    perform pg_temp.push(u, 'b', (
      select jsonb_agg(pg_temp.mov('m', jsonb_build_object('n', i * 1000 + n), 60000))
      from generate_series(1, 200) n));
  end loop;
  assert (select count(*) from public.sync_overwritten where user_id = u) = 500,
    'the list has an end';
  assert pg_temp.lost(u) -> 0 -> 'data' = '{"n": 3200}'
    and pg_temp.lost(u) -> 499 -> 'data' = '{"n": 1101}', 'the oldest went';
end $$;

-- At most 2,097,152 bytes of them, with their winners.
do $$
declare
  u uuid := pg_temp.new_user();
  v_count int;
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "a"}'));
  for i in 1..3 loop
    perform pg_temp.push(u, 'b', (
      select jsonb_agg(pg_temp.mov('m',
        jsonb_build_object('n', i * 1000 + n, 'x', repeat('x', 30000)), 60000) order by n)
      from generate_series(1, 200) n));
  end loop;
  select count(*) into v_count from public.sync_overwritten where user_id = u;
  assert v_count between 1 and 500 and (
    select sum(octet_length(data::text) + octet_length(winner::text)) <= 2097152
      -- Not one fewer than fit.
      and sum(octet_length(data::text) + octet_length(winner::text)) > 2097152 - 31000
    from public.sync_overwritten where user_id = u), 'the list has a size';
  assert (select array_agg((data ->> 'n')::int order by lost_at desc, id)
    = array(select generate_series(3200, 3201 - v_count, -1))
    from public.sync_overwritten where user_id = u), 'the newest stay, without a gap';
end $$;

-- Epoch and schema.
do $$
declare
  u uuid := pg_temp.new_user(false);
  v_record jsonb := jsonb_build_array(pg_temp.mov('m', '{}'));
begin
  assert pg_temp.pull(u) = '{"epoch": 0, "records": [], "cursor": 0, "more": false, "total": 0}',
    'a new account is empty';
  assert pg_temp.pull(u, 9) ->> 'cursor' = '9', 'an empty page keeps the cursor';
  assert pg_temp.push(u, 'a', v_record, 0) = '{"error": "epoch"}', 'no push without a set';
  assert pg_temp.add(u, 0, 1, v_record) = '{"error": "changed"}'
    and pg_temp.commit(u, 0, 0) = '{"error": "changed"}', '0 is no replacement';
  assert (select count(*) from public.sync_accounts where user_id = u) = 0, 'reading makes no row';

  perform pg_temp.start(u, 0, 0);
  assert pg_temp.push(u, 'a', v_record, 0) = '{"error": "epoch"}'
    and pg_temp.push(u, 'a', v_record, 1) = '{"error": "epoch"}', 'nor before its commit';
  perform pg_temp.commit(u, 1, 0);
  assert pg_temp.push(u, 'a', v_record, 0) = '{"error": "epoch"}'
    and pg_temp.push(u, 'a', v_record, 2) = '{"error": "epoch"}', 'a stale epoch is refused';
  assert pg_temp.pull(u) -> 'records' = '[]', 'and stores nothing';

  assert pg_temp.push(u, 'a', v_record, 1, 6) ? 'results', 'a newer app raises the schema';
  assert pg_temp.push(u, 'a', v_record, 1, 5) = '{"error": "update"}'
    and pg_temp.pull(u, 0, 500, 5) = '{"error": "update"}'
    and pg_temp.start(u, 1, 1, 5) = '{"error": "update"}', 'an older one is refused everywhere';
  assert pg_temp.pull(u, 0, 500, 7) ? 'records' and pg_temp.pull(u, 0, 500, 6) ? 'records',
    'reading raises nothing';
end $$;

-- pull -----------------------------------------------------------------------

do $$
declare
  u uuid := pg_temp.new_user();
  v_page jsonb;
begin
  perform pg_temp.push(u, 'a', jsonb_build_array(
    pg_temp.mov('1', '{}'), pg_temp.mov('2', '{}'), pg_temp.mov('3', '{}')));
  v_page := pg_temp.pull(u, 0, 2);
  assert v_page @> '{"epoch": 1, "cursor": 2, "more": true, "total": 3}'
    and v_page -> 'records' -> 0 ->> 'id' = '1' and v_page -> 'records' -> 1 ->> 'id' = '2'
    and jsonb_array_length(v_page -> 'records') = 2, 'the first page';

  perform pg_temp.push1(u, 'b', pg_temp.mov('1', '{"note": "new"}', 0, 1));
  v_page := pg_temp.pull(u, 2, 2);
  assert v_page @> '{"cursor": 4, "more": false, "total": null}'
    and v_page -> 'records' -> 0 ->> 'id' = '3'
    and v_page -> 'records' -> 1 @> '{"id": "1", "no": 4, "data": {"note": "new"}}',
    'an update between the pages is seen';
  assert pg_temp.pull(u, 4) = '{"epoch": 1, "records": [], "cursor": 4, "more": false, "total": null}',
    'the end';

  -- Only the first page counts: the set of this user, deleted records and all.
  perform pg_temp.push1(u, 'b', pg_temp.mov('2', '{"deleted_at": 1}', 0, 2));
  perform pg_temp.start(u, 1, 5);
  perform pg_temp.add(u, 2, 1, jsonb_build_array(pg_temp.mov('n', '{}')));
  assert pg_temp.pull(u, 0, 1) @> '{"more": true, "total": 3}', 'a set on its way is not in it';
  perform pg_temp.commit(u, 2, 1);
  assert pg_temp.pull(u) @> '{"total": 1}', 'the new set is counted, not the old one';
end $$;

-- Replacements ---------------------------------------------------------------

do $$
declare
  u uuid := pg_temp.new_user();
  v_before jsonb;
  v_part jsonb := jsonb_build_array(pg_temp.mov('n1', '{"note": "1"}', -99999999),
    pg_temp.mov('n2', '{"note": "2"}'));
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('old', '{"note": "a"}', 60000));
  perform pg_temp.push1(u, 'b', pg_temp.mov('old', '{"note": "b"}'));
  v_before := pg_temp.pull(u);
  assert pg_temp.start(u, 1, 1) = '{"error": "changed"}'
    and pg_temp.start(u, 0, 2) = '{"error": "changed"}', 'a start from a stale state is refused';

  -- The first one is given up for the second.
  assert pg_temp.start(u, 1, 2) = '{"replacement": 2}', 'a replacement opens';
  perform pg_temp.add(u, 2, 1, v_part);
  assert pg_temp.start(u, 1, 2) = '{"replacement": 3}', 'another one takes its place';
  assert (select count(*) from public.sync_records where user_id = u and epoch = 2) = 0,
    'the records of the first are gone';
  assert pg_temp.add(u, 2, 1, v_part) = '{"error": "changed"}'
    and pg_temp.commit(u, 2, 2) = '{"error": "changed"}', 'and it is closed';

  assert pg_temp.add(u, 3, 3, jsonb_build_array(pg_temp.mov('n3', '{}'))) = '{"ok": true}',
    'parts may come in any order';
  assert pg_temp.pull(u) = v_before, 'nothing shows before the commit';
  assert pg_temp.commit(u, 3, 3) = '{"error": "incomplete"}', 'a part is missing';
  assert pg_temp.commit(u, 3, 1) = '{"error": "incomplete"}', 'the count alone is not enough';
  assert pg_temp.pull(u) = v_before, 'a refused commit changes nothing';
  assert pg_temp.add(u, 3, 1, v_part) = '{"ok": true}'
    and pg_temp.add(u, 3, 1, v_part) = '{"ok": true}', 'a part may be sent twice';
  assert pg_temp.commit(u, 3, 2) = '{"error": "incomplete"}', 'more than was counted';

  assert pg_temp.commit(u, 3, 3) = '{"ok": true}', 'the set is complete';
  assert pg_temp.pull(u) @> '{"epoch": 3, "cursor": 3, "more": false}'
    and jsonb_path_query_array(pg_temp.pull(u), '$.records[*].id') = '["n1", "n2", "n3"]'
    and jsonb_path_query_array(pg_temp.pull(u), '$.records[*].no') = '[1, 2, 3]',
    'the new set, numbered in its order';
  assert (select max(changed_at) <= pg_temp.ms() from public.sync_records where user_id = u),
    'no time is in the future';
  assert pg_temp.lost(u) = '[]', 'the overwritten versions went with the old set';
  assert (select count(*) from public.sync_records where user_id = u) = 3
    and (select count(*) from public.sync_replacements where user_id = u) = 0, 'nothing is left over';

  assert pg_temp.commit(u, 3, 3) = '{"ok": true}', 'a commit may be sent twice';
  assert pg_temp.push(u, 'a', jsonb_build_array(pg_temp.mov('x', '{}')), 3)
    = '{"results": [{"outcome": "accepted", "no": 4}]}', 'numbers go on from the count';
  assert pg_temp.commit(u, 3, 3) = '{"ok": true}'
    and (pg_temp.pull(u) ->> 'cursor')::int = 4, 'even later, and it takes nothing back';
  assert pg_temp.add(u, 3, 1, v_part) = '{"error": "changed"}', 'a late part is refused';
  assert pg_temp.push(u, 'a', '[]', 1) = '{"error": "epoch"}', 'the old epoch is over';
end $$;

-- A change after the start.
do $$
declare
  u uuid := pg_temp.new_user();
begin
  perform pg_temp.start(u, 1, 0);
  perform pg_temp.push1(u, 'b', pg_temp.mov('m', '{}'));
  assert pg_temp.commit(u, 2, 0) = '{"error": "changed"}', 'the account moved on';
  assert pg_temp.seen(u, 'm') is not null, 'the newer change stays';
end $$;

-- The limits hold here too.
do $$
declare
  u uuid := pg_temp.new_user();
  v_one jsonb := jsonb_build_array(pg_temp.mov('m', '{}'));
begin
  perform pg_temp.start(u, 1, 0);
  assert pg_temp.add(u, 2, 20000, v_one) = '{"ok": true}', 'number 20,000 fits';
  assert pg_temp.add(u, 2, 20001, v_one) = '{"error": "full"}'
    and pg_temp.add(u, 2, 19999, v_one || v_one || v_one) = '{"error": "full"}'
    and pg_temp.add(u, 2, 9223372036854775807, v_one) = '{"error": "full"}', 'none above does';
  assert pg_temp.add(u, 2, 1, jsonb_build_array(
    pg_temp.mov('l', jsonb_build_object('n', repeat('x', 32768))))) = '{"error": "full"}',
    'a large record is refused';
  assert (select count(*) from public.sync_records where user_id = u) = 1, 'nothing else is stored';

  -- One record under two numbers, or two under one, never pass for a full set.
  perform pg_temp.start(u, 1, 0);
  perform pg_temp.add(u, 3, 1, v_one || v_one);
  assert pg_temp.commit(u, 3, 2) = '{"error": "incomplete"}', 'one record counts once';
  perform pg_temp.add(u, 3, 1, jsonb_build_array(pg_temp.mov('other', '{}')));
  assert pg_temp.commit(u, 3, 2) = '{"error": "incomplete"}', 'a number holds one record';
end $$;

-- And the one for the bytes, whatever the current set takes.
do $$
declare
  u uuid := pg_temp.new_user();
  v_part jsonb := jsonb_build_array(pg_temp.mov('p1', jsonb_build_object('n', repeat('x', 40))),
    pg_temp.mov('p2', jsonb_build_object('n', repeat('x', 42))));
begin
  perform pg_temp.fill(u, 16777216);
  perform pg_temp.start(u, 1, 2000);
  perform pg_temp.fill(u, 16777216 - 100, 2);
  assert pg_temp.add(u, 2, 1, v_part || jsonb_build_array(pg_temp.mov('p3', '{}')))
    = '{"error": "full"}', 'a part that passes the limit is refused';
  assert pg_temp.bytes(u, 2) = 16777216 - 100, 'and nothing of it is stored';
  assert pg_temp.add(u, 2, 1, v_part) = '{"ok": true}'
    and pg_temp.bytes(u, 2) = 16777216, 'one that reaches it fits';
  assert pg_temp.add(u, 2, 1, v_part) = '{"ok": true}'
    and pg_temp.bytes(u, 2) = 16777216, 'also when it is sent twice';
  assert pg_temp.add(u, 2, 2, jsonb_build_array(v_part -> 1, pg_temp.mov('p3', '{}')))
    = '{"error": "full"}', 'what is new in a part still counts';
end $$;

-- Parameters no honest client sends.
do $$
declare
  u uuid := pg_temp.new_user();
  v_good jsonb := pg_temp.mov('m', '{}');
  v_bad jsonb;
  v_query text;
begin
  foreach v_bad in array array[
    'null', '{}', '"x"', '[1]', '[null]', '[{}]',
    jsonb_build_array(v_good || '{"kind": "sync_accounts"}'),
    jsonb_build_array(v_good || '{"kind": null}'),
    jsonb_build_array(v_good - 'kind'),
    jsonb_build_array(v_good || jsonb_build_object('id', repeat('x', 65))),
    jsonb_build_array(v_good || '{"id": ""}'),
    jsonb_build_array(v_good || '{"id": 1}'),
    jsonb_build_array(v_good - 'id'),
    jsonb_build_array(v_good || '{"data": []}'),
    jsonb_build_array(v_good || '{"data": null}'),
    jsonb_build_array(v_good - 'data'),
    jsonb_build_array(v_good || '{"changedAt": "1"}'),
    jsonb_build_array(v_good - 'changedAt'),
    jsonb_build_array(v_good || '{"baseNo": "1"}'),
    jsonb_build_array(v_good - 'version'),
    jsonb_build_array(v_good || '{"version": "1"}'),
    jsonb_build_array(v_good || '{"version": -1}'),
    jsonb_build_array(v_good || '{"version": 1.5}'),
    jsonb_build_array(v_good || '{"version": 9223372036854775808}'),
    (select jsonb_agg(v_good) from generate_series(1, 201))
  ]::jsonb[] loop
    assert pg_temp.fails('authenticated', u,
      format('select public.sync_push(1, ''d'', 4, 0, %L)', v_bad)) = '22023'
      and pg_temp.fails('authenticated', u,
      format('select public.sync_replace_add(2, ''d'', 0, 1, %L)', v_bad)) = '22023',
      'refused: ' || left(v_bad::text, 100);
  end loop;

  foreach v_query in array array[
    'sync_push(1, ''d'', 4, 0, null)', 'sync_push(1, ''d'', 4, null, ''[]'')',
    'sync_push(1, ''d'', null, 0, ''[]'')', 'sync_push(1, null, 4, 0, ''[]'')',
    'sync_push(1, repeat(''d'', 65), 4, 0, ''[]'')', 'sync_push(1, '''', 4, 0, ''[]'')',
    'sync_pull(4, 0, 0)', 'sync_pull(4, 0, 501)', 'sync_pull(4, 0, null)',
    'sync_pull(4, -1, 500)', 'sync_pull(4, null, 500)', 'sync_pull(null, 0, 500)',
    'sync_replace_start(0, 0, null)',
    'sync_replace_add(2, ''d'', 0, 0, ''[]'')', 'sync_replace_add(2, ''d'', 0, null, ''[]'')',
    'sync_replace_add(2, null, 0, 1, ''[]'')', 'sync_replace_add(2, ''d'', null, 1, ''[]'')',
    'sync_replace_commit(2, -1)', 'sync_replace_commit(2, null)'
  ] loop
    assert pg_temp.fails('authenticated', u, 'select public.' || v_query) = '22023',
      'refused: ' || v_query;
  end loop;

  assert pg_temp.push(u, 'a', (select jsonb_agg(pg_temp.rec(k, repeat('x', 64), '{}', 0))
    from unnest(array['accounts', 'cards', 'categories', 'personal_debts', 'savings_goals',
      'loans', 'recurring_rules', 'installment_purchases', 'movements', 'card_statements',
      'wish_items', 'set_asides', 'settings']) k))
    #>> '{results,12,no}' = '13', 'every kind of the app is known';
  assert pg_temp.push(u, 'a', (select jsonb_agg(v_good) from generate_series(1, 200)))
    ? 'results', '200 records fit in a push';
end $$;

-- Leaving, and the daily job ---------------------------------------------------

do $$
declare
  u uuid := pg_temp.new_user();
  v_query text;
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "a"}', 60000));
  perform pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "b"}'));
  perform pg_temp.start(u, 1, 2);
  perform pg_temp.add(u, 2, 1, jsonb_build_array(pg_temp.mov('n', '{}')));
  assert pg_temp.rows_of(u) = 6, 'a row in every table';
  assert pg_temp.call(u, 'public.sync_delete_account()') = '{"ok": true}', 'the account goes';
  assert pg_temp.rows_of(u) = 0, 'and everything with it';
  for v_query in select query from calls loop
    assert pg_temp.call(u, v_query) = '{"error": "signed_out"}',
      'a token that outlives the account is signed out: ' || v_query;
  end loop;
  assert pg_temp.rows_of(u) = 0, 'and makes no new account';
end $$;

do $$
declare
  u uuid := pg_temp.new_user();
  w uuid := pg_temp.new_user();
begin
  perform pg_temp.push1(u, 'a', pg_temp.mov('m', '{"note": "a"}'));
  perform pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "old"}', 60000));
  update public.sync_overwritten set lost_at = now() - interval '7 days 1 minute' where user_id = u;
  assert pg_temp.lost(u) = '[]', 'after 7 days a version is not shown, job or not';
  perform pg_temp.push1(u, 'b', pg_temp.mov('m', '{"note": "new"}', 60000));
  update public.sync_overwritten set lost_at = now() - interval '6 days 23 hours'
    where user_id = u and data ->> 'note' = 'new';

  perform pg_temp.start(u, 1, 1);
  perform pg_temp.add(u, 2, 1, jsonb_build_array(pg_temp.mov('n', '{}')));
  update public.sync_replacements set started_at = now() - interval '25 hours' where user_id = u;
  perform pg_temp.start(w, 1, 0);
  perform pg_temp.add(w, 2, 1, jsonb_build_array(pg_temp.mov('n', '{}')));
  update public.sync_replacements set started_at = now() - interval '23 hours' where user_id = w;

  perform public.sync_cleanup();

  assert (select array_agg(data ->> 'note') from public.sync_overwritten where user_id = u)
    = array['new'], 'only versions older than 7 days go';
  assert pg_temp.commit(u, 2, 1) = '{"error": "changed"}'
    and (select count(*) from public.sync_records where user_id = u) = 1
    and pg_temp.seen(u, 'm') is not null, 'an old replacement goes, the account''s set stays';
  assert pg_temp.commit(w, 2, 1) = '{"ok": true}', 'a younger one stays open';
end $$;

rollback;
\echo sync_test.sql: passed
