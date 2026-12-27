-- One account can be in the list twice, for example when a bank writes three of its digits in one email and four in
-- another. Merging keeps both rows and only points one at the other, so it can be undone and nothing is rewritten.
alter table public.accounts
  add column merged_into uuid,
  -- What it was called before the person renamed it. The app still knows its bank by this, such as for the logo.
  add column first_name text,
  drop constraint accounts_status_check,
  add constraint accounts_status_check check (status in ('open', 'closed', 'removed', 'not_mine', 'merged')),
  add constraint accounts_merged_check check ((status = 'merged') = (merged_into is not null) and merged_into is distinct from id),
  -- With the owner in the key, an account can only be merged into one of the same person.
  add foreign key (merged_into, user_id) references public.accounts (id, user_id);
create index accounts_merged on public.accounts (merged_into, user_id) where merged_into is not null;

-- As before, but an account also counts what is on the ones merged into it, however many steps that takes.
create or replace view public.account_amounts with (security_invoker = true) as
with recursive members as (
  select id as account_id, id as member, type, user_id from public.accounts where status <> 'merged'
  union
  select m.account_id, a.id, a.type, a.user_id from members m join public.accounts a on a.merged_into = m.member
), whole as (
  select account_id, array_agg(member) as ids from members group by account_id
)
select a.id as account_id, a.user_id, b.confirmed_at, b.source,
  b.amount_minor + case when a.type = 'card' then -1 else 1 end * coalesce((
    -- A move between two halves of one account changes nothing.
    select sum((case when e.to_account = any (w.ids) then 1 else 0 end - case when e.from_account = any (w.ids) then 1 else 0 end)
      * coalesce(e.taka_minor, case when e.currency = 'BDT' then e.amount_minor end, 0))
    from public.shown_entries e
    where e.user_id = a.user_id and (e.from_account = any (w.ids) or e.to_account = any (w.ids)) and e.deleted_at is null and not e.already_counted
      -- Someone who types an old payment after counting has just remembered it, so it still changes the amount.
      and case when e.source = 'manual' then e.created_at else e.happened_at end > b.confirmed_at), 0)::bigint as amount_minor,
  -- The person typed something else than the messages say.
  b.source = 'typed' and exists (select 1 from public.balances m where m.account_id = any (w.ids) and m.source = 'message') as was_corrected,
  -- When the person last said so themselves.
  (select max(confirmed_at) from public.balances where account_id = any (w.ids) and source = 'typed') as typed_at
from whole w
join public.accounts a on a.id = w.account_id
cross join lateral (
  -- What is owed on a card says nothing about a bank account, so an amount only counts for the same sort.
  select t.* from public.balances t join members m on m.account_id = a.id and m.member = t.account_id
  where t.currency = 'BDT' and (m.type = 'card') = (a.type = 'card') order by t.confirmed_at desc, t.id limit 1) b;

-- The last digits a message shows, so the app can say how many emails each number of an account was found in.
alter table public.entry_messages add column tails text[] not null default '{}';
-- The next sync fills them in for the entries that are here already.
update public.gmail_connections set entries_stale = true;
