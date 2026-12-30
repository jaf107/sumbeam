-- A credit card's limit and the picture of its front (CC19, CC21, CC22). Empty until the person sets them.
alter table public.accounts
  -- "one" is one limit in taka; "parts" is a taka part and a dollar part. Empty means not known yet.
  add column limit_kind text check (limit_kind in ('one', 'parts')),
  -- The one limit, or the taka part's limit, in paisa.
  add column limit_minor bigint check (limit_minor > 0),
  -- The dollar part's limit, in cents. Only with "parts".
  add column dollar_limit_minor bigint check (dollar_limit_minor > 0),
  -- "bank" is the bank's sample picture, "drawn" a drawn card, "photo" the person's own photo, which stays on the
  -- device. Empty means the bank's picture when the app has one, else a drawn card.
  add column picture text check (picture in ('bank', 'drawn', 'photo')),
  -- The place of the drawn card's colour in the app's list.
  add column picture_colour smallint check (picture_colour between 0 and 99),
  add constraint accounts_dollar_limit_check check (dollar_limit_minor is null or limit_kind = 'parts');
