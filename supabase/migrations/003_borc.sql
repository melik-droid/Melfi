-- Melfi — Plan 4 (Borç) şema genişletmesi: kart son 4 hanesi

alter table public.credit_card_profiles
  add column if not exists last4 text;
