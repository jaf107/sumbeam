-- Which filters the person keeps at the top of their Inbox. "All" is always there.
alter table public.settings
  add column inbox_filters text[] not null default '{account,moneyOut,moneyIn,transfers}'
    check (inbox_filters <@ array['account', 'moneyOut', 'moneyIn', 'transfers', 'large', 'lastWeek']);
