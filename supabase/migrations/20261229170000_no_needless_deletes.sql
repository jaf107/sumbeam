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

-- An entry the person deletes is erased 30 days later (`private.clean_up`). A sign-in could write an old day there and
-- have everything erased the next night, so the database writes its own time. Our server's own writes are left as they are.
create function private.deleted_now() returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and new.deleted_at is not null
    and (tg_op = 'INSERT' or new.deleted_at is distinct from old.deleted_at) then
    new.deleted_at := now();
  end if;
  return new;
end $$;
create trigger deleted_now before insert or update of deleted_at on public.corrections
  for each row execute function private.deleted_now();
