-- Melfi — Plan 5 (Birikim + Plan) şema genişletmesi: birikim hareketleri ve alım sırası

create table if not exists public.savings_moves (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  goal_id text not null,
  amount_kurus bigint not null check (amount_kurus > 0),
  at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.purchase_queue (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  amount_kurus bigint not null check (amount_kurus > 0),
  added_at timestamptz not null,
  postponed_until timestamptz,
  decision text check (decision in ('bought', 'dropped')),
  decided_at timestamptz,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

alter table public.savings_moves enable row level security;
alter table public.purchase_queue enable row level security;

create policy "savings_moves_owner_all" on public.savings_moves
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "purchase_queue_owner_all" on public.purchase_queue
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
