-- A card statement that came as a PDF in a bill email (CC18). Only the phone reads Gmail and keeps these, locked;
-- the server's copy of this table stays empty. `pdf` is the bank's file as base64, still under the bank's password if
-- it had one, so the person can open it again. `lines` are the statement's lines as the reader found them, and
-- `whole` is false when a dated line couldn't be read, so nothing is said about entries missing from it.
create table public.card_statements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  card_id uuid not null,
  message_id uuid not null,
  billed_on date not null,
  pdf text not null,
  lines jsonb not null default '[]'::jsonb,
  whole boolean not null default false,
  unique (message_id),
  foreign key (card_id, user_id) references public.accounts (id, user_id) on delete cascade,
  foreign key (message_id, user_id) references public.messages (id, user_id) on delete cascade
);
create index card_statements_card on public.card_statements (card_id, user_id);

alter table public.card_statements enable row level security;
revoke all on public.card_statements from anon, authenticated;
grant select, insert, update, delete on public.card_statements to service_role;
-- The app loads this table as it loads the others, so it may read its own rows; it is empty on the server.
grant select on public.card_statements to authenticated;
create policy read_own on public.card_statements for select to authenticated using (user_id = (select auth.uid()));
