-- Banks the Inbox shouldn't ask about when their messages stop, such as "acc-key:SMS" for "Stop asking", or
-- "acc-key:SMS@2026-12-20" for "I didn't use it" after the message of that day. A newer message asks again.
alter table public.settings add column not_quiet text[] not null default '{}';
