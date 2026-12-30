-- A card with a taka part and a dollar part can move taka into its dollar part (CC20). That is a transfer from the card
-- to the same card, so a transfer may have the same account on both sides. It changes what is owed by nothing.
alter table public.entries
  drop constraint entries_check,
  add constraint entries_check check (from_account is distinct from to_account or from_account is null or kind = 'transfer');
