-- An entry keeps its row, and so its categories, when messages are matched again.
alter table public.entries
  add column key uuid,
  add column outside_tail text,
  add constraint entries_key unique (user_id, key);

alter table public.gmail_connections drop column history_id;
alter table public.gmail_connections rename column last_synced_at to synced_to;
alter table public.gmail_connections
  add column busy_until timestamptz,
  -- When the last check began. The person waiting longest goes first, even if their checks keep failing.
  add column checked_at timestamptz,
  -- Set while saved messages have not reached the entries yet, so a run that stops halfway is repaired by the next one.
  add column entries_stale boolean not null default false;

-- One-time codes that tie Google's answer to the person who asked to connect.
create table public.gmail_states (
  state text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  expires_at timestamptz not null
);
create index gmail_states_user on public.gmail_states (user_id);
alter table public.gmail_states enable row level security;
revoke all on public.gmail_states from anon, authenticated;
grant select, insert, delete on public.gmail_states to service_role;
create policy server_only on public.gmail_states for all to authenticated using (false) with check (false);

-- The saved Google access goes when the connection goes, including when an account is deleted.
create schema if not exists private;
revoke all on schema private from public;
create function private.forget_gmail_token() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  delete from vault.secrets where id = old.token_secret_id;
  return null;
end $$;
create trigger forget_token after delete on public.gmail_connections for each row execute function private.forget_gmail_token();
create trigger forget_old_token after update of token_secret_id on public.gmail_connections for each row
  when (old.token_secret_id is distinct from new.token_secret_id) execute function private.forget_gmail_token();
