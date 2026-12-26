-- Places for what the finished screens show and ask, which the first design of the tables didn't have yet.

-- Settings -----------------------------------------------------------------------------------------------------------

alter table public.settings
  add column light_or_dark text not null default 'phone' check (light_or_dark in ('phone', 'light', 'dark')),
  -- For each theme the person changed: its colours.
  add column own_colours jsonb not null default '{}' check (jsonb_typeof(own_colours) = 'object' and pg_column_size(own_colours) < 4000),
  add column ask_worth_monthly boolean not null default true,
  add column notices text[] not null default '{questions,expectedMoney,cardBill,otherBill,cardFee,biggestDay}'
    check (notices <@ array['questions', 'expectedMoney', 'cardBill', 'otherBill', 'cardFee', 'biggestDay', 'week']),
  -- Payments the person said are no monthly bill, by name.
  add column not_monthly text[] not null default '{}',
  add column salary_answered boolean not null default false,
  -- What the person decided about SMS. Empty until they were asked.
  add column sms text check (sms in ('working', 'turned_off', 'not_set_up')),
  drop column notify_inbox, -- replaced by the list of notices
  drop column notify_bills,
  drop column notify_expected,
  drop column notify_problems;

-- Entries ------------------------------------------------------------------------------------------------------------

alter domain public.entry_label drop constraint entry_label_check;
alter domain public.entry_label add constraint entry_label_check check (value in (
  'salary', 'side_income', 'gift', 'insurance', 'scholarship', 'interest', 'halal_profit', 'other',
  'lent', 'borrowed', 'interest_given', 'interest_charged', 'yearly_fee', 'other_fee',
  'share_paid_back')); -- a friend's share, which was taken off the purchase

-- The account's amount already includes it, such as spending the person explained after a balance had dropped.
alter table public.entries add column already_counted boolean not null default false;

alter table public.corrections
  -- What friends gave back, so only the person's own share counts.
  add column paid_back_minor bigint not null default 0 check (paid_back_minor >= 0),
  -- Money the person was waiting for.
  add column was_expected boolean not null default false;

create or replace view public.shown_entries with (security_invoker = true) as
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
  c.deleted_at,
  coalesce(c.paid_back_minor, 0) as paid_back_minor,
  coalesce(c.was_expected, false) as was_expected,
  e.key,
  e.already_counted
from public.entries e
left join public.corrections c on c.entry_id = e.id;

-- What each account holds now: the last confirmed amount, and what came and went since. For a card it is what is owed.
-- An account without a confirmed amount has none here, so the app asks instead of guessing.
create view public.account_amounts with (security_invoker = true) as
select a.id as account_id, a.user_id, b.confirmed_at, b.source,
  b.amount_minor + case when a.type = 'card' then -1 else 1 end * coalesce((
    select sum(case when e.to_account = a.id then 1 else -1 end * coalesce(e.taka_minor, case when e.currency = 'BDT' then e.amount_minor end, 0))
    from public.shown_entries e
    where e.user_id = a.user_id and a.id in (e.from_account, e.to_account) and e.deleted_at is null and not e.already_counted
      -- Someone who types an old payment after counting has just remembered it, so it still changes the amount.
      and case when e.source = 'manual' then e.created_at else e.happened_at end > b.confirmed_at), 0)::bigint as amount_minor,
  -- The person typed something else than the messages say.
  b.source = 'typed' and exists (select 1 from public.balances m where m.account_id = a.id and m.source = 'message') as was_corrected,
  -- When the person last said so themselves.
  (select max(confirmed_at) from public.balances where account_id = a.id and source = 'typed') as typed_at
from public.accounts a
cross join lateral (
  select * from public.balances where account_id = a.id and currency = 'BDT' order by confirmed_at desc, id limit 1) b;
revoke all on public.account_amounts from anon, authenticated;
grant select on public.account_amounts to authenticated, service_role;

-- Investments --------------------------------------------------------------------------------------------------------

alter table public.investments
  drop column type,
  add column kind text not null default 'other' check (kind in ('monthly', 'has_end', 'other')),
  add column monthly_minor bigint check (monthly_minor > 0),
  add column monthly_day int check (monthly_day between 1 and 31),
  add column account_id uuid,
  add column started_on date,
  add column end_is_rough boolean not null default false, -- only the month is known
  add column expected_minor bigint check (expected_minor > 0),
  add column asks_again_on date,
  add foreign key (account_id, user_id) references public.accounts (id, user_id) on delete set null (account_id);
create index investments_account on public.investments (account_id, user_id);

-- Expected money and bills --------------------------------------------------------------------------------------------

alter table public.expected
  add column day_of_month int check (day_of_month between 1 and 31),
  add column next_on date,
  add column is_rough boolean not null default false, -- only the month is known
  -- For a bill: nothing up to this day is still to pay, and why.
  add column done_until date,
  add column done_because text check (done_because in ('paid', 'skipped')),
  add column asks_again_on date;

-- Card bills and yearly fees -----------------------------------------------------------------------------------------

alter table public.card_bills
  add column came_by text not null default 'email' check (came_by in ('email', 'locked_file', 'person')),
  add column skipped boolean not null default false;

-- Added to the app's own count when the person corrects it. Each way of avoiding the fee has its own count.
alter table public.card_fee_rules
  add column count_correction bigint not null default 0,
  add column position int not null default 0; -- the main way first
alter table public.card_fee_years
  drop column count_correction,
  add column count_is_unsure boolean not null default false,
  add column must_ask boolean, -- whether the bank waives it only when asked; empty means "not sure"
  add column points_used boolean not null default false,
  add column also_cards uuid[] not null default '{}',
  add column charge_is_wrong boolean not null default false,
  add column kept_charge uuid;
