-- The day's exchange rates (C34): taka for one unit of each currency. Public numbers with nothing about any person, so
-- every signed-in person and device may read them. Only the server's own key writes them (supabase/functions/rates).
create table public.rates (
  day date not null,
  currency text not null check (currency ~ '^[A-Z]{3}$'),
  taka numeric not null check (taka > 0),
  source text not null,
  primary key (day, currency)
);

alter table public.rates enable row level security;
revoke all on public.rates from anon, authenticated;
grant select on public.rates to authenticated;
create policy "Every signed-in person reads the rates" on public.rates for select to authenticated using (true);
