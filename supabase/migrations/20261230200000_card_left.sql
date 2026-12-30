-- What a card's bank said is left after each payment (CC21): [{account, minor, currency, named}], where "named" means
-- the message wrote the currency. It is for the card's page only and is never counted as money the person has.
alter table public.entries
  add column card_left jsonb check (card_left is null or (jsonb_typeof(card_left) = 'array' and pg_column_size(card_left) < 2000));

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
  e.taka_is_rough and not coalesce('taka_minor' = any (c.changed), false) as taka_is_rough,
  e.card_left
from public.entries e
left join public.corrections c on c.entry_id = e.id;

-- The next sync reads card messages again, so their amounts left are kept.
update public.gmail_connections set entries_stale = true;
