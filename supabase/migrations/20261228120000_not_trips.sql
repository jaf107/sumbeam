-- Trips the person said weren't trips, such as "SAR:2026-10-17", so the Inbox doesn't ask about them again.
alter table public.settings add column not_trips text[] not null default '{}';
