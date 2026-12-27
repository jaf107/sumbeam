-- How the logos of banks, cards and MFS look, for all accounts and for one.
alter table public.settings
  add column logo_colours text not null default 'theirOwn' check (logo_colours in ('theirOwn', 'theme', 'chosen'));

alter table public.accounts
  -- The person wants the simple icon, even when the app has the logo.
  add column plain_icon boolean not null default false,
  -- The place of the picked colour in the app's list. Empty until the person picks one.
  add column icon_colour smallint check (icon_colour between 0 and 99);
