-- The Reminders page has a switch for "A bank goes quiet". The phone makes the reminders; only the switch is kept here.

alter table public.settings drop constraint settings_notices_check;
alter table public.settings add constraint settings_notices_check
  check (notices <@ array['questions', 'expectedMoney', 'cardBill', 'otherBill', 'cardFee', 'biggestDay', 'week', 'bankQuiet']);

-- The Inbox reminder comes at 9:00 pm unless the person picks another time. Rows already there keep theirs.
alter table public.settings alter column summary_time set default '21:00';
