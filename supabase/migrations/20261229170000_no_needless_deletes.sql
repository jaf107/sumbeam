-- A stolen sign-in can do what the app can do. The app never deletes rows of these tables: it marks them instead (an
-- account is closed, an entry is corrected), so the sign-in may not delete them either. Deleting the whole account
-- goes through our server, which asks for a fresh email code (`server/account.ts`).
--
-- The app still deletes rows it saves itself, one by one, through `save_changes`: balances it typed, shops, a split's
-- categories, investment moves and values, card fee rules, years and choices. And a new device deletes its handover.
revoke delete on
  public.accounts, public.card_bills, public.categories, public.corrections, public.devices, public.expected,
  public.expected_times, public.investments, public.settings
from authenticated;
