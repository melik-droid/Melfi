-- Melfi — Plan 3 (Para) şema genişletmesi: inceleme kutusu ve işyeri kuralları

alter table public.transactions
  add column if not exists needs_review boolean not null default false;

create table if not exists public.merchant_rules (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  pattern text not null,
  category_id text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

alter table public.merchant_rules enable row level security;

create policy "merchant_rules_owner_all" on public.merchant_rules
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
