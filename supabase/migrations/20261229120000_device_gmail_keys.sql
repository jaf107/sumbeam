-- A device that reads Gmail itself keeps its Google refresh token. The server keeps only a sha256 of it, so `/gmail/pass`
-- swaps a token only for the person it was given to, and a stolen token is useless without that person's sign-in.
create table public.device_gmail_keys (
  user_id uuid not null references auth.users (id) on delete cascade,
  token_hash text not null,
  -- A simple limit on passes: `passes` counted since `counted_from`, at most one hour ago.
  counted_from timestamptz not null default now(),
  passes int not null default 0,
  primary key (user_id, token_hash)
);
alter table public.device_gmail_keys enable row level security;
revoke all on public.device_gmail_keys from anon, authenticated;
grant select, insert, update, delete on public.device_gmail_keys to service_role;
create policy server_only on public.device_gmail_keys for all to authenticated using (false) with check (false);
