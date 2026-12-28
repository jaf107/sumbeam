-- Sync across devices (G14 to G16). Our server keeps only locked boxes and passes them between the person's devices.
-- It can read who owns a row, which device made it and when. Only the person's devices hold the key to the boxes.

-- One change, locked with the person's data key. Each device merges the other devices' changes itself.
create table public.locked_changes (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  device_id uuid not null,
  -- The clock at the row's own insert, not at the start of the request, so a device that reads again from a minute
  -- before the newest row it saw misses nothing.
  made_at timestamptz not null default clock_timestamp(),
  box text not null
);
create index locked_changes_by_time on public.locked_changes (user_id, made_at);

-- The data key, locked with the way back in the person picked: a passkey, a passcode or a recovery key (G15). A new
-- device reads it when no other device is at hand. One row per person, replaced when they pick another way.
create table public.locked_keys (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  locked jsonb not null,
  made_at timestamptz not null default now()
);

-- The data key on its way to a new device (G14). The new device shows a QR code with a one-time public key and this
-- row's id. A device already in locks the data key with that public key and adds the row. The new device takes it and
-- deletes it.
create table public.device_handoffs (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  box text not null,
  made_at timestamptz not null default now()
);

alter table public.locked_changes enable row level security;
alter table public.locked_keys enable row level security;
alter table public.device_handoffs enable row level security;

revoke all on public.locked_changes, public.locked_keys, public.device_handoffs from anon, authenticated;
-- A change is never edited. Deleting is allowed, so old changes can be folded together later.
grant select, insert, delete on public.locked_changes, public.device_handoffs to authenticated;
grant select, insert, update, delete on public.locked_keys to authenticated;
grant select, insert, update, delete on public.locked_changes, public.locked_keys, public.device_handoffs to service_role;

create policy own_rows on public.locked_changes for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own_rows on public.locked_keys for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own_rows on public.device_handoffs for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
