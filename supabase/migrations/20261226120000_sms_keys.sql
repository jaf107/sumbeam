-- The key a person puts in their iPhone Shortcut. It can only add messages. Only its fingerprint is saved, so nobody who
-- reads the database can use it. Making a new key ends the old one.
create table public.sms_keys (
  user_id uuid primary key references auth.users (id) on delete cascade,
  fingerprint text not null unique,
  made_at timestamptz not null default now(),
  -- How many messages came on one day, saved or not. It stops a key that got out from flooding the account.
  counted_on date not null default current_date,
  count int not null default 0
);
alter table public.sms_keys enable row level security;
revoke all on public.sms_keys from anon, authenticated;
grant select, insert, update, delete on public.sms_keys to service_role;
create policy server_only on public.sms_keys for all to authenticated using (false) with check (false);
