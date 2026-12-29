-- A provident fund is taken from the salary before it reaches the bank, so no message shows it. The person types its
-- monthly amount once and the app adds the months by itself, after the month in started_on and until stopped_on.
alter table public.investments
  drop constraint investments_kind_check,
  add constraint investments_kind_check check (kind in ('monthly', 'has_end', 'other', 'provident_fund')),
  add column stopped_on date;
