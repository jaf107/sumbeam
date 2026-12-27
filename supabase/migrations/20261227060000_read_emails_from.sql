-- The person chooses how far back emails are read. Until they do, it is the 90 days before they connected Gmail.
alter table public.gmail_connections
  add column read_from timestamptz not null
    default (date_trunc('day', now() at time zone 'Asia/Dhaka' - interval '90 days') at time zone 'Asia/Dhaka'),
  add column start_choice text not null default 'quarter' check (start_choice in ('month', 'quarter', 'year', 'day')),
  -- Everything from here to synced_to is read. It moves back while older mail is read, until it reaches read_from.
  add column covered_from timestamptz,
  -- Mail is still waiting, so the schedule doesn't leave it for hours.
  add column unfinished boolean not null default true,
  -- The last time the person went further back: when they asked, up to which day it reads, and how many emails that is.
  add column older_since timestamptz,
  add column older_until timestamptz,
  add column older_total int,
  add column older_left int;
update public.gmail_connections set covered_from = created_at - interval '90 days',
  read_from = date_trunc('day', (created_at - interval '90 days') at time zone 'Asia/Dhaka') at time zone 'Asia/Dhaka';

-- Chosen in the setup, before Google is asked.
alter table public.gmail_states add column start_choice text check (start_choice in ('month', 'quarter', 'year', 'day')), add column read_from timestamptz;
