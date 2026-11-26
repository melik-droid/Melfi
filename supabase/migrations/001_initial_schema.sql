-- Melfi — Supabase PostgreSQL Şeması ve Row Level Security (RLS) Politikaları
-- Bu SQL dosyasını Supabase Dashboard -> SQL Editor üzerinden çalıştırabilirsin.

create table if not exists public.accounts (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  type text not null,
  bank_name text,
  currency text not null default 'TRY',
  balance_kurus bigint not null default 0,
  color_hex integer not null default 1013358,
  is_archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.credit_card_profiles (
  account_id text primary key references public.accounts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  credit_limit_kurus bigint not null,
  closing_day integer not null,
  due_day integer not null,
  min_payment_rate double precision not null default 0.40,
  contractual_monthly_rate double precision not null default 0.045,
  overdue_monthly_rate double precision not null default 0.048,
  kkdf_rate double precision not null default 0.15,
  bsmv_rate double precision not null default 0.15,
  updated_at timestamptz not null default now()
);

create table if not exists public.transactions (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  account_id text not null references public.accounts(id) on delete cascade,
  counterparty_account_id text,
  category_id text,
  type text not null,
  amount_kurus bigint not null,
  occurred_at timestamptz not null,
  description text not null,
  note text,
  is_fixed boolean not null default false,
  installment_plan_id text,
  installment_number integer,
  import_hash text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.loans (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  bank_name text,
  loan_type text not null default 'consumer',
  principal_kurus bigint not null,
  remaining_principal_kurus bigint not null,
  monthly_interest_rate double precision not null,
  kkdf_rate double precision not null default 0.15,
  bsmv_rate double precision not null default 0.15,
  term_months integer not null,
  paid_installments integer not null default 0,
  monthly_installment_kurus bigint not null,
  first_due_date timestamptz not null,
  is_closed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

-- RLS etkinleştirme
alter table public.accounts enable row level security;
alter table public.credit_card_profiles enable row level security;
alter table public.transactions enable row level security;
alter table public.loans enable row level security;

-- Sadece kendi verisine erişim politikaları
create policy "accounts_owner_all" on public.accounts
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "credit_card_profiles_owner_all" on public.credit_card_profiles
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "transactions_owner_all" on public.transactions
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "loans_owner_all" on public.loans
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
