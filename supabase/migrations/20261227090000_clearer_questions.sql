-- What the clearer Inbox questions need.

-- A purchase in dollars on a card with its own dollar limit has no exact cost until that bill is paid. Until then its
-- cost is worked out from the latest rate, and the app says "about".
alter table public.entries add column taka_is_rough boolean not null default false;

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
  e.already_counted,
  -- An amount the person typed is exact.
  e.taka_is_rough and not coalesce('taka_minor' = any (c.changed), false) as taka_is_rough
from public.entries e
left join public.corrections c on c.entry_id = e.id;

-- What the person added to the lists: kinds of money in, labels such as a trip, and the icon each one has.
alter table public.settings
  add column own_income_kinds text[] not null default '{}' check (cardinality(own_income_kinds) <= 100 and pg_column_size(own_income_kinds) < 8000),
  add column own_labels text[] not null default '{}' check (cardinality(own_labels) <= 200 and pg_column_size(own_labels) < 16000),
  add column own_icons jsonb not null default '{}' check (jsonb_typeof(own_icons) = 'object' and pg_column_size(own_icons) < 16000);
alter table public.corrections add constraint corrections_tags_check check (cardinality(tags) <= 20 and pg_column_size(tags) < 4000);

-- The next sync works every entry out again, with the costs of older purchases in dollars.
update public.gmail_connections set entries_stale = true;
