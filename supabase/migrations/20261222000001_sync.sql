-- Sync: every user's records, and the functions that are the only way to them.
--
-- The client roles have no rights on the tables. Each function takes the user
-- from the session, never from a parameter, and answers an expected refusal
-- with {"error": …}. A malformed call raises invalid_parameter_value, with a
-- message that never holds a record's contents: it may reach a log. For the
-- same reason the tables have no check constraints, whose errors print the row.
--
-- Times are milliseconds since 1970. Every version of a record that is stored
-- takes the account's next number, so "what is new" is "what has a number above
-- the last one I saw". All writers lock the account's row first: numbers then
-- become visible in order, and a reader cannot miss one.
--
-- A set holds at most 20,000 records and 16,777,216 bytes of data as Postgres
-- writes it. The bytes are added up when they are needed: a stored total could
-- drift. A replacement has the same limits, apart from the current set.

-- Tables ---------------------------------------------------------------------

create table public.sync_accounts (
  user_id uuid primary key references auth.users on delete cascade,
  -- Which set of records is the account's; 0 until the first one is there.
  epoch bigint not null default 0,
  last_no bigint not null default 0,
  -- The newest app schema seen. Older apps would drop fields they do not know.
  schema int not null default 0,
  -- Never given twice, also when a replacement is given up.
  next_epoch bigint not null default 1
);

-- The others hang on the account, not on auth.users: deleting a user then waits
-- for a push that is running instead of getting into a deadlock with it.
create table public.sync_records (
  user_id uuid not null references public.sync_accounts on delete cascade,
  -- The account's epoch, or that of the open replacement, which nobody sees.
  epoch bigint not null,
  kind text not null,
  id text not null,
  data jsonb not null,
  changed_at bigint not null,
  -- The device that wrote this version, and which of its changes it was. The
  -- count only grows, so it tells a request that was long on its way.
  device text not null,
  version bigint not null,
  no bigint not null,
  primary key (user_id, epoch, kind, id)
);
create unique index sync_records_no on public.sync_records (user_id, epoch, no);

-- A new set of records on its way. One per user at most.
create table public.sync_replacements (
  user_id uuid primary key references public.sync_accounts on delete cascade,
  epoch bigint not null,
  -- The account as it was at the start.
  base_epoch bigint not null,
  base_no bigint not null,
  schema int not null,
  started_at timestamptz not null default now()
);

-- The versions that lost a conflict.
create table public.sync_overwritten (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.sync_accounts on delete cascade,
  kind text not null,
  record_id text not null,
  data jsonb not null,
  winner jsonb not null,
  lost_at timestamptz not null default clock_timestamp()
);
create index sync_overwritten_user on public.sync_overwritten (user_id, lost_at);

-- Supabase opens new tables in `public` to the client roles. No policy exists
-- either, so that a grant made by mistake still shows nothing.
alter table public.sync_accounts enable row level security;
alter table public.sync_records enable row level security;
alter table public.sync_replacements enable row level security;
alter table public.sync_overwritten enable row level security;
revoke all on public.sync_accounts, public.sync_records, public.sync_replacements,
  public.sync_overwritten from public, anon, authenticated, service_role;

-- Helpers --------------------------------------------------------------------

-- Not in `public`, so the API does not offer them.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated, service_role;

-- The session's user, or null. A token outlives a deleted account for a while,
-- so the user has to exist too.
create function private.sync_user() returns uuid
language sql stable set search_path = '' as $$
  select u.id from auth.users u where u.id = auth.uid()
    -- Only a session that began with a code by e-mail. Supabase's sign-up also
    -- takes a password for any address, from someone who cannot read its mail.
    and auth.jwt() -> 'amr' @> '[{"method": "otp"}]'
$$;

create function private.sync_now() returns bigint
language sql volatile set search_path = '' as $$
  select floor(extract(epoch from clock_timestamp()) * 1000)::bigint
$$;

-- A change's time by the server's clock: shifted by how far the device's clock
-- is off, and never in the future. Numeric, as clients can send any number.
create function private.sync_time(p_changed numeric, p_device_now bigint, p_now bigint)
returns bigint language sql immutable set search_path = '' as $$
  select greatest(0, least(p_changed + (p_now::numeric - p_device_now), p_now))::bigint
$$;

-- More than 32,768 bytes, counted as the device does: compact JSON. Postgres
-- writes a space after each colon and comma, which are counted off again.
create function private.sync_too_large(p_data jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select case
    when octet_length(p_data::text) <= 32768 then false
    -- The spaces are never more than a third, so no need to count them.
    when octet_length(p_data::text) > 49152 then true
    else octet_length(p_data::text) - (
      select coalesce(sum(case jsonb_typeof(node)
        when 'object' then greatest(0, 2 * (select count(*) from jsonb_object_keys(node)) - 1)
        when 'array' then greatest(0, jsonb_array_length(node) - 1)
        else 0
      end), 0)
      from jsonb_path_query(p_data, 'strict $.**') node
    ) > 32768
  end
$$;

-- What makes two versions different for a user. The times differ by themselves.
create function private.sync_content(p_data jsonb) returns jsonb
language sql immutable set search_path = '' as $$
  select (p_data - array['updated_at', 'generated_through']) || case
    when jsonb_typeof(p_data -> 'movements') = 'array' then jsonb_build_object('movements', (
      select coalesce(jsonb_agg(case jsonb_typeof(m)
        when 'object' then m - array['updated_at', 'generated_through']
        else m
      end order by n), '[]')
      from jsonb_array_elements(p_data -> 'movements') with ordinality as t(m, n)
    ))
    else '{}'
  end
$$;

-- Written by a recurring rule, and not touched by the user yet.
create function private.sync_generated(p_data jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(p_data ->> 'generated' = '1', false)
$$;

create function private.sync_record(p_record public.sync_records) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object('kind', p_record.kind, 'id', p_record.id,
    'data', p_record.data, 'changedAt', p_record.changed_at, 'no', p_record.no)
$$;

-- Refuses what no version of the app sends.
create function private.sync_check(p_device text, p_now bigint, p_records jsonb)
returns void language plpgsql immutable set search_path = '' as $$
begin
  if p_device is null or length(p_device) not between 1 and 64 then
    raise invalid_parameter_value using message = 'p_device must have 1 to 64 characters';
  end if;
  if p_now is null then
    raise invalid_parameter_value using message = 'p_now is missing';
  end if;
  if p_records is null or jsonb_typeof(p_records) <> 'array' then
    raise invalid_parameter_value using message = 'p_records must be an array';
  end if;
  if jsonb_array_length(p_records) > 200 then
    raise invalid_parameter_value using message = 'p_records may hold 200 records';
  end if;
  if exists (
    select from jsonb_array_elements(p_records) r
    where (
      jsonb_typeof(r) = 'object'
      and jsonb_typeof(r -> 'kind') = 'string'
      and r ->> 'kind' in ('accounts', 'cards', 'categories', 'personal_debts',
        'savings_goals', 'loans', 'recurring_rules', 'installment_purchases', 'movements',
        'card_statements', 'wish_items', 'set_asides', 'settings')
      and jsonb_typeof(r -> 'id') = 'string'
      and length(r ->> 'id') between 1 and 64
      and jsonb_typeof(r -> 'data') = 'object'
      and jsonb_typeof(r -> 'changedAt') = 'number'
      and coalesce(jsonb_typeof(r -> 'baseNo'), 'null') in ('number', 'null')
      and case when jsonb_typeof(r -> 'version') = 'number' then
        (r ->> 'version')::numeric between 0 and 9223372036854775807
        and (r ->> 'version')::numeric % 1 = 0
      end
    ) is not true
  ) then
    raise invalid_parameter_value using message = 'p_records holds a malformed record';
  end if;
end $$;

create function private.sync_check_schema(p_schema int) returns void
language plpgsql immutable set search_path = '' as $$
begin
  if p_schema is null or p_schema < 1 then
    raise invalid_parameter_value using message = 'p_schema must be 1 or more';
  end if;
end $$;

-- The API ----------------------------------------------------------------------

-- Stores a device's changes, each in turn. Answers what became of each.
create function public.sync_push(
  p_epoch bigint, p_device text, p_schema int, p_now bigint, p_records jsonb
) returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
  v_now constant bigint := private.sync_now();
  v_account public.sync_accounts;
  v_count int;
  v_bytes bigint;
  v_in jsonb;
  v_data jsonb;
  v_time bigint;
  v_version bigint;
  v_old public.sync_records;
  -- How many of its device's changes this one is ahead of the stored version;
  -- null when another device wrote that.
  v_ahead numeric;
  v_generated boolean;
  v_old_generated boolean;
  v_wins boolean;
  -- How many bytes the set would grow by, and whether it has no room for them.
  v_growth int;
  v_full boolean;
  v_lost boolean := false;
  v_results jsonb[] := '{}';
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  perform private.sync_check_schema(p_schema);
  perform private.sync_check(p_device, p_now, p_records);

  select * into v_account from public.sync_accounts where user_id = v_user for update;
  if p_schema < v_account.schema then return '{"error": "update"}'; end if;
  -- The first set arrives through a replacement, so epoch 0 takes no push.
  if not found or v_account.epoch = 0 or p_epoch is distinct from v_account.epoch then
    return '{"error": "epoch"}';
  end if;

  select count(*), coalesce(sum(octet_length(data::text)), 0) into v_count, v_bytes
    from public.sync_records where user_id = v_user and epoch = v_account.epoch;

  for v_in in
    select r.value from jsonb_array_elements(p_records) with ordinality as r(value, n) order by r.n
  loop
    v_data := v_in -> 'data';
    if private.sync_too_large(v_data) then
      v_results := v_results || jsonb_build_object('outcome', 'tooLarge', 'no', null);
      continue;
    end if;
    v_time := private.sync_time((v_in ->> 'changedAt')::numeric, p_now, v_now);
    v_version := (v_in ->> 'version')::bigint;

    select * into v_old from public.sync_records
      where user_id = v_user and epoch = v_account.epoch
        and kind = v_in ->> 'kind' and id = v_in ->> 'id';
    v_ahead := case when v_old.device = p_device then v_version::numeric - v_old.version end;
    v_growth := octet_length(v_data::text) - coalesce(octet_length(v_old.data::text), 0);
    v_full := v_growth > 0 and v_bytes + v_growth > case
      -- A deletion only adds a time, to a purchase also one for each of its
      -- installments, and has to work in a full account too: up to 64 bytes
      -- more for each of 20,000 records.
      when v_growth <= 64 * (1 + case jsonb_typeof(v_data -> 'movements')
          when 'array' then jsonb_array_length(v_data -> 'movements') else 0 end)
        and v_old.data is not null and v_old.data ->> 'deleted_at' is null
        and v_data ->> 'deleted_at' is not null then 18057216
      else 16777216
    end;

    if v_old.no is null then
      v_full := v_full or v_count >= 20000;

    elsif private.sync_content(v_data) = private.sync_content(v_old.data)
      and coalesce(v_ahead <= 0, v_time <= v_old.changed_at)
    then
      -- Nothing new: a push repeated after a lost reply, or what another device
      -- did as well, before. If made again later it is stored anew, below: a
      -- change from in between must not win over it, whatever its device knew.
      v_results := v_results || jsonb_build_object('outcome', 'accepted', 'no', v_old.no);
      continue;

    elsif private.sync_content(v_data) = private.sync_content(v_old.data)
      or (v_in ->> 'baseNo')::numeric = v_old.no or v_ahead > 0
    then
      -- The device knew the stored version. A wrong clock must not make the new
      -- one look older than it.
      v_time := greatest(v_time, v_old.changed_at);

    else
      v_generated := private.sync_generated(v_data);
      v_old_generated := private.sync_generated(v_old.data);
      v_wins := case
        -- Sent before the stored version and long on its way. That delay looks
        -- like a later time, but the device has changed the record since.
        when v_ahead < 0 then false
        when v_generated <> v_old_generated then v_old_generated
        when v_generated then false
        else v_time > v_old.changed_at
      end;
      -- A version that wins but does not fit overwrites nothing.
      if not v_generated and not v_old_generated and not (v_wins and v_full) then
        -- A push repeated after a lost reply loses again, but is listed once.
        insert into public.sync_overwritten (user_id, kind, record_id, data, winner)
          select v_user, v_old.kind, v_old.id, l.data, l.winner
          from (select case when v_wins then v_old.data else v_data end as data,
            case when v_wins then v_data else v_old.data end as winner) l
          where not exists (
            select from public.sync_overwritten o
            where o.user_id = v_user and o.kind = v_old.kind and o.record_id = v_old.id
              and o.data = l.data
          );
        v_lost := true;
      end if;
      if not v_wins then
        v_results := v_results || jsonb_build_object('outcome', 'lost', 'no', v_old.no,
          'current', private.sync_record(v_old));
        continue;
      end if;
    end if;

    if v_full then
      v_results := v_results || jsonb_build_object('outcome', 'full', 'no', null);
      continue;
    end if;
    v_bytes := v_bytes + v_growth;
    if v_old.no is null then v_count := v_count + 1; end if;

    v_account.last_no := v_account.last_no + 1;
    insert into public.sync_records
        (user_id, epoch, kind, id, data, changed_at, device, version, no)
      values (v_user, v_account.epoch, v_in ->> 'kind', v_in ->> 'id', v_data, v_time,
        p_device, v_version, v_account.last_no)
      on conflict (user_id, epoch, kind, id) do update set data = excluded.data,
        changed_at = excluded.changed_at, device = excluded.device,
        version = excluded.version, no = excluded.no;
    v_results := v_results
      || jsonb_build_object('outcome', 'accepted', 'no', v_account.last_no);
  end loop;

  if v_lost then
    -- Conflicts are cheap to make up, so the list has an end: 500 versions, and
    -- 2,097,152 bytes with their winners. One alone never takes that many.
    delete from public.sync_overwritten where id in (
      select l.id from (
        select o.id, row_number() over newest as n,
          sum(octet_length(o.data::text) + octet_length(o.winner::text)) over newest as bytes
        from public.sync_overwritten o where o.user_id = v_user
        window newest as (order by o.lost_at desc, o.id)
      ) l
      where l.n > 500 or l.bytes > 2097152
    );
  end if;
  update public.sync_accounts set last_no = v_account.last_no, schema = p_schema
    where user_id = v_user;
  return jsonb_build_object('results', to_jsonb(v_results));
end $$;

-- A page of the records numbered above `p_after`. Stable, so all of it reads one
-- snapshot: a replacement committed meanwhile cannot leave half a set. The first
-- page also says how many records the set has.
create function public.sync_pull(p_schema int, p_after bigint, p_limit int)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
  v_account public.sync_accounts;
  v_result jsonb;
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  perform private.sync_check_schema(p_schema);
  if p_after is null or p_after < 0 then
    raise invalid_parameter_value using message = 'p_after must be 0 or more';
  end if;
  if p_limit is null or p_limit not between 1 and 500 then
    raise invalid_parameter_value using message = 'p_limit must be between 1 and 500';
  end if;

  select * into v_account from public.sync_accounts where user_id = v_user;
  if p_schema < v_account.schema then return '{"error": "update"}'; end if;

  -- One more than asked for tells whether there are more.
  select jsonb_build_object(
      'epoch', coalesce(v_account.epoch, 0),
      'records', coalesce(jsonb_agg(private.sync_record(page.r) order by page.n)
        filter (where page.n <= p_limit), '[]'),
      'cursor', coalesce(max((page.r).no) filter (where page.n <= p_limit), p_after),
      'more', count(*) > p_limit,
      'total', case when p_after = 0 then (
        select count(*) from public.sync_records r
        where r.user_id = v_user and r.epoch = v_account.epoch
      ) end)
    into v_result
    from (
      select r, row_number() over (order by r.no) as n
      from public.sync_records r
      where r.user_id = v_user and r.epoch = v_account.epoch and r.no > p_after
      order by r.no limit p_limit + 1
    ) page;
  return v_result;
end $$;

-- Opens a new set of records, to replace the account as the device last saw it.
-- An earlier one that is still open is given up, with its records.
create function public.sync_replace_start(p_epoch bigint, p_last_no bigint, p_schema int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
  v_account public.sync_accounts;
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  perform private.sync_check_schema(p_schema);

  begin
    insert into public.sync_accounts (user_id) values (v_user) on conflict do nothing;
  exception when foreign_key_violation then
    -- Deleted since the first line.
    return '{"error": "signed_out"}';
  end;
  select * into v_account from public.sync_accounts where user_id = v_user for update;
  if not found then return '{"error": "signed_out"}'; end if;

  if p_schema < v_account.schema then return '{"error": "update"}'; end if;
  if p_epoch is distinct from v_account.epoch or p_last_no is distinct from v_account.last_no then
    return '{"error": "changed"}';
  end if;

  delete from public.sync_records where user_id = v_user and epoch <> v_account.epoch;
  delete from public.sync_replacements where user_id = v_user;
  insert into public.sync_replacements (user_id, epoch, base_epoch, base_no, schema)
    values (v_user, v_account.next_epoch, v_account.epoch, v_account.last_no, p_schema);
  update public.sync_accounts set next_epoch = next_epoch + 1 where user_id = v_user;
  return jsonb_build_object('replacement', v_account.next_epoch);
end $$;

-- Adds a part, numbered from `p_first_no`. Nobody sees it before the commit.
create function public.sync_replace_add(
  p_replacement bigint, p_device text, p_now bigint, p_first_no bigint, p_records jsonb
) returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
  v_now constant bigint := private.sync_now();
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  perform private.sync_check(p_device, p_now, p_records);
  if p_first_no is null or p_first_no < 1 then
    raise invalid_parameter_value using message = 'p_first_no must be 1 or more';
  end if;

  -- Locked, or a part could still arrive in a set that was just committed.
  perform from public.sync_accounts where user_id = v_user for update;
  if not exists (
    select from public.sync_replacements where user_id = v_user and epoch = p_replacement
  ) then
    return '{"error": "changed"}';
  end if;
  if p_first_no > 20001 - jsonb_array_length(p_records)
    or exists (
      select from jsonb_array_elements(p_records) r where private.sync_too_large(r -> 'data')
    )
    or (
      select coalesce(sum(octet_length(s.data::text)), 0) from public.sync_records s
      where s.user_id = v_user and s.epoch = p_replacement
    ) + (
      -- Without what is there already, from the same part sent before.
      select coalesce(sum(octet_length((r -> 'data')::text)), 0)
      from jsonb_array_elements(p_records) r
      where not exists (
        select from public.sync_records s
        where s.user_id = v_user and s.epoch = p_replacement
          and s.kind = r ->> 'kind' and s.id = r ->> 'id'
      )
    ) > 16777216
  then
    return '{"error": "full"}';
  end if;

  -- What is there already stays: a part may be sent twice. A number or a record
  -- that comes twice by mistake leaves a gap, which the commit refuses.
  insert into public.sync_records
      (user_id, epoch, kind, id, data, changed_at, device, version, no)
    select v_user, p_replacement, r.value ->> 'kind', r.value ->> 'id', r.value -> 'data',
      private.sync_time((r.value ->> 'changedAt')::numeric, p_now, v_now), p_device,
      (r.value ->> 'version')::bigint, p_first_no + r.n - 1
    from jsonb_array_elements(p_records) with ordinality as r(value, n)
    on conflict do nothing;
  return '{"ok": true}';
end $$;

-- Makes the new set the account's, in one step, if it is complete and the
-- account is still as it was at the start.
create function public.sync_replace_commit(p_replacement bigint, p_count int)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
  v_account public.sync_accounts;
  v_new public.sync_replacements;
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  if p_count is null or p_count < 0 then
    raise invalid_parameter_value using message = 'p_count must be 0 or more';
  end if;

  select * into v_account from public.sync_accounts where user_id = v_user for update;
  -- Done before, and the reply was lost.
  if v_account.epoch > 0 and v_account.epoch = p_replacement then return '{"ok": true}'; end if;

  select * into v_new from public.sync_replacements
    where user_id = v_user and epoch = p_replacement;
  if not found or v_new.base_epoch <> v_account.epoch or v_new.base_no <> v_account.last_no then
    return '{"error": "changed"}';
  end if;
  -- No number is there twice, so these three leave no gap.
  if (
    select count(*) <> p_count or min(no) <> 1 or max(no) <> p_count
    from public.sync_records where user_id = v_user and epoch = p_replacement
  ) then
    return '{"error": "incomplete"}';
  end if;

  delete from public.sync_records where user_id = v_user and epoch <> p_replacement;
  delete from public.sync_overwritten where user_id = v_user;
  delete from public.sync_replacements where user_id = v_user;
  update public.sync_accounts set epoch = p_replacement, last_no = p_count,
    schema = greatest(schema, v_new.schema) where user_id = v_user;
  return '{"ok": true}';
end $$;

-- The versions that lost in the last 7 days, the latest first.
create function public.sync_overwritten_list()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  return jsonb_build_object('versions', (
    select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'kind', o.kind,
      'recordId', o.record_id, 'data', o.data, 'winner', o.winner,
      'lostAt', floor(extract(epoch from o.lost_at) * 1000)::bigint)
      order by o.lost_at desc, o.id), '[]')
    from public.sync_overwritten o
    -- The daily job may be late.
    where o.user_id = v_user and o.lost_at > now() - interval '7 days'
  ));
end $$;

-- Deletes the user and, by cascade, everything of theirs.
create function public.sync_delete_account()
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_user constant uuid := private.sync_user();
begin
  if v_user is null then return '{"error": "signed_out"}'; end if;
  delete from auth.users where id = v_user;
  return '{"ok": true}';
end $$;

-- The daily job, for every user. Accounts that are busy wait for the next day.
create function public.sync_cleanup()
returns void language plpgsql volatile security definer set search_path = '' as $$
declare
  v_old record;
begin
  delete from public.sync_overwritten where lost_at < now() - interval '7 days';

  for v_old in
    select r.user_id, r.epoch
    from public.sync_accounts a join public.sync_replacements r on r.user_id = a.user_id
    where r.started_at < now() - interval '1 day'
    for update skip locked
  loop
    delete from public.sync_records where user_id = v_old.user_id and epoch = v_old.epoch;
    delete from public.sync_replacements where user_id = v_old.user_id;
  end loop;
end $$;

-- Rights -----------------------------------------------------------------------

-- Supabase opens new functions in `public` to the client roles, and Postgres
-- opens all of them to everyone.
do $$
declare
  v_function regprocedure;
begin
  for v_function in
    select oid from pg_catalog.pg_proc
    where pronamespace in ('public'::regnamespace, 'private'::regnamespace)
      and proname like 'sync\_%'
  loop
    execute format('revoke all on function %s from public, anon, authenticated, service_role',
      v_function);
  end loop;
end $$;

grant execute on function
  public.sync_push(bigint, text, int, bigint, jsonb),
  public.sync_pull(int, bigint, int),
  public.sync_replace_start(bigint, bigint, int),
  public.sync_replace_add(bigint, text, bigint, bigint, jsonb),
  public.sync_replace_commit(bigint, int),
  public.sync_overwritten_list(),
  public.sync_delete_account()
to authenticated;
