-- Places for everything version 1 keeps. The rules from the technical plan still hold: whole poisha only, and every
-- row belongs to one person. Two more start here:
--   * What was read is kept apart from the message text, so entries stay when the text is deleted after 90 days.
--   * What the person corrected is kept apart from what was read, so reading again never overwrites it.

-- Accounts -----------------------------------------------------------------------------------------------------------

alter table public.accounts
  drop column hidden,
  drop column opening_minor, -- replaced by the balances table
  drop column opening_at,
  -- A removed or "not mine" account keeps its row, so a later message never brings it back by itself.
  add column status text not null default 'open' check (status in ('open', 'closed', 'removed', 'not_mine')),
  add column status_at timestamptz,
  add column islamic boolean not null default false,
  -- What the bank's extra money is called on this account, once the person has said.
  add column earns text check (earns in ('interest', 'halal_profit'));
create index accounts_user on public.accounts (user_id);

-- Every confirmed amount, so the app can show where a figure came from and when.
create table public.balances (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  account_id uuid not null,
  amount_minor bigint not null,
  currency text not null default 'BDT' check (currency ~ '^[A-Z]{3}$'),
  confirmed_at timestamptz not null,
  source text not null default 'typed' check (source in ('typed', 'message')),
  message_id uuid,
  unique (account_id, message_id, currency),
  foreign key (account_id, user_id) references public.accounts (id, user_id) on delete cascade,
  foreign key (message_id, user_id) references public.messages (id, user_id) on delete set null (message_id)
);
create index balances_latest on public.balances (user_id, account_id, confirmed_at desc);
create index balances_account on public.balances (account_id, user_id);
create index balances_message on public.balances (message_id, user_id);

-- Messages -----------------------------------------------------------------------------------------------------------

-- The text is encrypted by the server with a key that is not in the database. It is empty once it has been deleted.
alter table public.messages alter column body drop not null;
alter table public.messages add column erased_at timestamptz;
comment on column public.messages.erased_at is 'Set when its entry was deleted for good. Only the fact that it was handled is left.';

-- The app may list messages, but only the server can open their text.
revoke select on public.messages from authenticated;
grant select (id, user_id, channel, sender, received_at, erased_at, created_at) on public.messages to authenticated;

create table public.readings (
  message_id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  result jsonb not null,
  -- When the reader improves, messages read by an older one are read again while their text is still there.
  reader_version int not null,
  foreign key (message_id, user_id) references public.messages (id, user_id) on delete cascade
);
create index readings_user on public.readings (user_id);

-- Entries and corrections --------------------------------------------------------------------------------------------

-- What kind of money it was. Lent, borrowed and given-away interest are neither spending nor income.
create domain public.entry_label as text check (value in (
  'salary', 'side_income', 'gift', 'insurance', 'scholarship', 'interest', 'halal_profit', 'other',
  'lent', 'borrowed', 'interest_given'));

alter table public.entries add column label public.entry_label;

-- One row for each entry the person changed. `changed` names the fields that count, so a field can also be emptied.
create table public.corrections (
  entry_id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  changed text[] not null default '{}' check (changed <@ array[
    'kind', 'from_account', 'to_account', 'amount_minor', 'taka_minor', 'happened_at', 'party', 'note', 'label']),
  kind text check (kind in ('spend', 'cash_withdrawal', 'card_payment', 'transfer', 'transfer_out', 'transfer_in', 'money_in', 'refund')),
  from_account uuid,
  to_account uuid,
  amount_minor bigint check (amount_minor > 0),
  taka_minor bigint,
  happened_at timestamptz,
  party text,
  note text,
  label public.entry_label,
  tags text[] not null default '{}',
  -- A deleted entry can be brought back for 30 days.
  deleted_at timestamptz,
  updated_at timestamptz not null default now(),
  check (kind is not null or not 'kind' = any (changed)),
  check (amount_minor is not null or not 'amount_minor' = any (changed)),
  check (happened_at is not null or not 'happened_at' = any (changed)),
  foreign key (entry_id, user_id) references public.entries (id, user_id) on delete cascade,
  foreign key (from_account, user_id) references public.accounts (id, user_id),
  foreign key (to_account, user_id) references public.accounts (id, user_id)
);
create index corrections_user on public.corrections (user_id);
create index corrections_deleted on public.corrections (deleted_at) where deleted_at is not null;
create index corrections_from on public.corrections (from_account, user_id);
create index corrections_to on public.corrections (to_account, user_id);

-- The entries as the person should see them: what was read, with their corrections on top.
create view public.shown_entries with (security_invoker = true) as
select
  e.id, e.user_id, e.source, e.currency, e.outside_tail, e.arrived_at, e.created_at,
  case when 'kind' = any (c.changed) then c.kind else e.kind end as kind,
  case when 'from_account' = any (c.changed) then c.from_account else e.from_account end as from_account,
  case when 'to_account' = any (c.changed) then c.to_account else e.to_account end as to_account,
  case when 'amount_minor' = any (c.changed) then c.amount_minor else e.amount_minor end as amount_minor,
  case when 'taka_minor' = any (c.changed) then c.taka_minor else e.taka_minor end as taka_minor,
  case when 'happened_at' = any (c.changed) then c.happened_at else e.happened_at end as happened_at,
  case when 'party' = any (c.changed) then c.party else e.party end as party,
  case when 'note' = any (c.changed) then c.note else e.note end as note,
  case when 'label' = any (c.changed) then c.label else e.label end as label,
  coalesce(c.tags, '{}') as tags,
  coalesce(c.changed, '{}') as changed,
  c.deleted_at
from public.entries e
left join public.corrections c on c.entry_id = e.id;

-- The app adds entries by hand. Every later change goes into corrections, for both kinds of entry.
revoke insert, update, delete on public.entries from authenticated;
grant insert on public.entries to authenticated;
drop policy own_rows on public.entries;
create policy read_own on public.entries for select to authenticated using (user_id = (select auth.uid()));
create policy add_by_hand on public.entries for insert to authenticated
  with check (user_id = (select auth.uid()) and source = 'manual' and key is null);

-- Categories and shops -----------------------------------------------------------------------------------------------

-- A category with entries can't be deleted until they are moved to another one.
alter table public.entry_categories
  drop constraint entry_categories_category_id_user_id_fkey,
  add foreign key (category_id, user_id) references public.categories (id, user_id),
  add column chosen_by text not null default 'person' check (chosen_by in ('person', 'shop'));

-- The category each shop belongs to. Without one, the shop has been asked about but not sorted yet.
create table public.shops (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null, -- in capitals, as the reader compares it
  category_id uuid,
  unique (user_id, name),
  foreign key (category_id, user_id) references public.categories (id, user_id)
);
create index shops_category on public.shops (category_id, user_id);

-- Investments -------------------------------------------------------------------------------------------------------

create table public.investments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  type text not null default 'other' check (type in ('fund', 'dps', 'fdr', 'project', 'shares', 'other')),
  halal text check (halal in ('yes', 'no', 'not_sure')),
  ends_on date,
  ask_monthly boolean not null default true,
  finished_at timestamptz,
  untracked_at timestamptz,
  created_at timestamptz not null default now(),
  unique (id, user_id)
);
create index investments_user on public.investments (user_id);

-- Money put in, money that came back, and money lost. Linked to an entry when there is one.
create table public.investment_moves (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  investment_id uuid not null,
  type text not null check (type in ('put_in', 'came_back', 'lost')),
  amount_minor bigint not null check (amount_minor > 0),
  moved_on date not null,
  entry_id uuid,
  foreign key (investment_id, user_id) references public.investments (id, user_id) on delete cascade,
  foreign key (entry_id, user_id) references public.entries (id, user_id) on delete set null (entry_id)
);
create index investment_moves_user on public.investment_moves (user_id);
create index investment_moves_investment on public.investment_moves (investment_id, user_id);
create index investment_moves_entry on public.investment_moves (entry_id, user_id);

-- What the person typed when asked what it is worth.
create table public.investment_values (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  investment_id uuid not null,
  checked_on date not null,
  amount_minor bigint not null check (amount_minor >= 0),
  primary key (investment_id, checked_on),
  foreign key (investment_id, user_id) references public.investments (id, user_id) on delete cascade
);
create index investment_values_user on public.investment_values (user_id);

-- Expected money and bills ------------------------------------------------------------------------------------------

create table public.expected (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  direction text not null check (direction in ('in', 'out')),
  type text not null default 'other' check (type in ('salary', 'payout', 'bill', 'instalment', 'other')),
  amount_minor bigint check (amount_minor > 0), -- empty means "not sure"
  repeats text not null default 'once' check (repeats in ('once', 'monthly', 'yearly')),
  account_id uuid,
  investment_id uuid,
  stopped_at timestamptz,
  created_at timestamptz not null default now(),
  unique (id, user_id),
  foreign key (account_id, user_id) references public.accounts (id, user_id) on delete set null (account_id),
  foreign key (investment_id, user_id) references public.investments (id, user_id) on delete cascade
);
create index expected_user on public.expected (user_id);
create index expected_account on public.expected (account_id, user_id);
create index expected_investment on public.expected (investment_id, user_id);

-- Each time it should happen, such as this month's rent.
create table public.expected_times (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  expected_id uuid not null,
  due_on date, -- empty means "not sure"
  amount_minor bigint check (amount_minor > 0),
  status text not null default 'waiting' check (status in ('waiting', 'asked', 'done', 'skipped', 'not_coming')),
  entry_id uuid,
  unique (expected_id, due_on),
  foreign key (expected_id, user_id) references public.expected (id, user_id) on delete cascade,
  foreign key (entry_id, user_id) references public.entries (id, user_id) on delete set null (entry_id)
);
create index expected_times_due on public.expected_times (user_id, due_on);
create index expected_times_expected on public.expected_times (expected_id, user_id);
create index expected_times_entry on public.expected_times (entry_id, user_id);

-- Card bills and yearly fees ----------------------------------------------------------------------------------------

create table public.card_bills (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  card_id uuid not null,
  currency text not null default 'BDT' check (currency ~ '^[A-Z]{3}$'),
  billed_on date not null,
  due_on date,
  -- Empty when the bill arrived but its amount is not known yet.
  amount_minor bigint check (amount_minor >= 0),
  minimum_minor bigint check (minimum_minor >= 0),
  message_id uuid,
  unique (card_id, billed_on, currency),
  foreign key (card_id, user_id) references public.accounts (id, user_id) on delete cascade,
  foreign key (message_id, user_id) references public.messages (id, user_id) on delete set null (message_id)
);
create index card_bills_user on public.card_bills (user_id, due_on);
create index card_bills_card on public.card_bills (card_id, user_id);
create index card_bills_message on public.card_bills (message_id, user_id);

-- One way to avoid a card's yearly fee. A card can have two, and either is enough.
create table public.card_fee_rules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  card_id uuid not null,
  target text not null check (target in ('purchases', 'amount', 'points', 'no_fee', 'not_sure')),
  -- A number of purchases, points, or whole poisha.
  needed bigint check (needed > 0),
  foreign key (card_id, user_id) references public.accounts (id, user_id) on delete cascade
);
create index card_fee_rules_user on public.card_fee_rules (user_id);
create index card_fee_rules_card on public.card_fee_rules (card_id, user_id);

create table public.card_fee_years (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  card_id uuid not null,
  starts_on date, -- empty means "not sure", so no deadline is shown
  fee_minor bigint check (fee_minor >= 0),
  -- Added to the app's own count when the person corrects it.
  count_correction bigint not null default 0,
  status text not null default 'counting' check (status in ('counting', 'waived', 'charged', 'reversed')),
  unique nulls not distinct (card_id, starts_on),
  foreign key (card_id, user_id) references public.accounts (id, user_id) on delete cascade
);
create index card_fee_years_user on public.card_fee_years (user_id);
create index card_fee_years_card on public.card_fee_years (card_id, user_id);

-- Purchases the person chose to count or leave out.
create table public.card_fee_choices (
  entry_id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  counts boolean not null,
  foreign key (entry_id, user_id) references public.entries (id, user_id) on delete cascade
);
create index card_fee_choices_user on public.card_fee_choices (user_id);

-- Settings and devices ----------------------------------------------------------------------------------------------

create table public.settings (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  -- This choice can reveal religion, so it can't be saved without consent.
  money_style text check (money_style in ('halal', 'regular')),
  money_style_consent_at timestamptz,
  -- When the person agreed to their messages being read and kept on a server outside Bangladesh.
  reading_consent_at timestamptz,
  theme text not null default 'default',
  summary_time time not null default '20:00', -- Dhaka time
  notify_inbox boolean not null default true,
  notify_bills boolean not null default true,
  notify_expected boolean not null default true,
  notify_problems boolean not null default true,
  ask_cash_weekly boolean not null default true,
  check (money_style is null or money_style_consent_at is not null)
);

create table public.devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  platform text not null check (platform in ('iphone', 'android', 'tablet', 'web')),
  session_id uuid not null unique, -- the sign-in to end when this device is removed
  push_token text,
  last_seen_at timestamptz not null default now()
);
create index devices_user on public.devices (user_id);

-- Who can reach what ------------------------------------------------------------------------------------------------

do $$
declare
  name text;
  -- The person changes these in the app.
  theirs text[] := array['corrections', 'shops', 'investments', 'investment_moves', 'investment_values', 'expected',
    'expected_times', 'card_bills', 'card_fee_rules', 'card_fee_years', 'card_fee_choices', 'settings', 'devices'];
begin
  foreach name in array theirs || array['balances', 'readings'] loop
    execute format('alter table public.%I enable row level security', name);
    execute format('revoke all on public.%I from anon, authenticated', name);
    execute format('grant select, insert, update, delete on public.%I to service_role', name);
  end loop;
  foreach name in array theirs loop
    execute format('grant select, insert, update, delete on public.%I to authenticated', name);
    execute format('create policy own_rows on public.%I for all to authenticated
      using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', name);
  end loop;
end $$;

-- An amount from a message can't be changed, only followed by a newer one.
grant select, insert on public.balances to authenticated;
create policy read_own on public.balances for select to authenticated using (user_id = (select auth.uid()));
create policy type_own on public.balances for insert to authenticated
  with check (user_id = (select auth.uid()) and source = 'typed' and message_id is null);

grant select on public.readings to authenticated;
create policy read_own on public.readings for select to authenticated using (user_id = (select auth.uid()));

revoke all on public.shown_entries from anon, authenticated;
grant select on public.shown_entries to authenticated, service_role;

-- Daily clean-up ----------------------------------------------------------------------------------------------------

create function private.clean_up() returns void language plpgsql security definer set search_path = '' as $$
declare
  gone uuid[];
begin
  update public.messages set body = null where body is not null and received_at < now() - interval '90 days';

  -- Entries deleted over 30 days ago are erased. Their messages stay as empty marks, so they are never read again.
  select coalesce(array_agg(entry_id), '{}') into gone from public.corrections where deleted_at < now() - interval '30 days';
  delete from public.questions q using public.entries e
    where e.id = any (gone) and q.user_id = e.user_id and (strpos(q.key, e.key::text) > 0 or strpos(q.detail::text, e.key::text) > 0);
  delete from public.readings where message_id in (select message_id from public.entry_messages where entry_id = any (gone));
  delete from public.balances where message_id in (select message_id from public.entry_messages where entry_id = any (gone));
  update public.messages set body = null, sender = '', erased_at = now()
    where id in (select message_id from public.entry_messages where entry_id = any (gone));
  delete from public.entries where id = any (gone);
end $$;
revoke all on function private.clean_up() from public;
