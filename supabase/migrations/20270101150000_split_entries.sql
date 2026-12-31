-- Splitting an entry into parts (T13). Each part is one row of `entry_categories`. The row with `is_rest` is the
-- entry's own category and holds what the other parts leave, so the parts always add up to the entry. Its
-- `amount_minor` is the whole amount, as before; the app works out the rest.
alter table public.entry_categories
  add column is_rest boolean not null default true,
  -- The entry a part goes with. No foreign key: a rebuild may replace that entry, and the link then moves with
  -- the person's other work. The link changes no totals.
  add column linked_entry_id uuid;

-- Until now an entry had one row, but keep only one rest per entry in case an entry has several.
update public.entry_categories ec set is_rest = false
where exists (
  select 1 from public.entry_categories other
  where other.entry_id = ec.entry_id and other.user_id = ec.user_id and other.category_id < ec.category_id
);

create unique index entry_categories_one_rest on public.entry_categories (entry_id, user_id) where is_rest;
