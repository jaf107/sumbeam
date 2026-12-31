-- Step 5 of moving off server reading (docs/move-day.md): after a person's data is on their devices, our server stops
-- reading their Gmail and SMS, and later deletes what it can read. The moderator runs both, one person at a time:
--   select private.stop_server_reading('<user id>');
--   select private.delete_server_copy('<user id>');
-- Only the database owner can run them. The app's sign-ins can't, and can't see who moved.
create table public.moved_off_server (
  user_id uuid primary key references auth.users (id) on delete cascade,
  moved_at timestamptz not null default now()
);
alter table public.moved_off_server enable row level security;
revoke all on public.moved_off_server from anon, authenticated;
grant select on public.moved_off_server to service_role;
create policy server_only on public.moved_off_server for all to authenticated using (false) with check (false);
create policy no_guests on public.moved_off_server as restrictive for all to authenticated -- as every table (guest mode)
  using (not coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false))
  with check (not coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false));

-- The server refuses to read for a person in `moved_off_server` (`server/routes.ts`, `server/sms.ts`), so an old web
-- app can't connect Gmail to the server again. The Gmail key is deleted without asking Google to end it: the web app uses
-- the same Google client, and Google may end all of that client's keys when one is ended (S21). The iPhone and Mac apps
-- have their own client.
create function private.stop_server_reading(person uuid) returns void language sql set search_path = '' as $$
  insert into public.moved_off_server (user_id) values (person) on conflict do nothing;
  delete from public.gmail_connections where user_id = person; -- the trigger `forget_token` deletes the key in the vault
  delete from public.sms_keys where user_id = person;
$$;

-- Everything the server could read, after the devices have it. Kept: sign-ins and `devices`, sync's locked tables, and
-- the hashes of the devices' Gmail keys. `test/moved_off_server.test.ts` checks that no other table keeps a row.
create function private.delete_server_copy(person uuid) returns void language plpgsql set search_path = '' as $$
declare
  t text;
begin
  if not exists (select 1 from public.moved_off_server where user_id = person) then
    raise exception 'Run private.stop_server_reading first';
  end if;
  foreach t in array array['entry_messages', 'entry_categories', 'corrections', 'questions', 'readings', 'card_statements',
    'card_bills', 'card_fee_choices', 'card_fee_years', 'card_fee_rules', 'balances', 'expected_times', 'expected',
    'investment_moves', 'investment_values', 'investments', 'entries', 'messages', 'shops', 'categories', 'settings', 'accounts'] loop
    execute format('delete from public.%I where user_id = $1', t) using person;
  end loop;
end $$;

revoke all on function private.stop_server_reading(uuid), private.delete_server_copy(uuid) from public;
