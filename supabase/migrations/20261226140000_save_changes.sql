-- The app sends everything one tap changed in one go. Either all of it is saved or none of it, so an entry never
-- arrives without the amount that belongs to it. Sending the same changes twice does no harm, because the app gives
-- every new row its id.

-- What an investment holds, as the person sees it. `investment_moves` only links single payments to their entries.
alter table public.investments
  add column put_in_minor bigint not null default 0 check (put_in_minor >= 0),
  add column came_back_minor bigint not null default 0 check (came_back_minor >= 0);

-- An amount the app worked out after an older entry was changed or deleted. The person didn't type it.
alter table public.balances drop constraint balances_source_check;
alter table public.balances add constraint balances_source_check check (source in ('typed', 'message', 'worked_out'));
alter policy type_own on public.balances
  with check (user_id = (select auth.uid()) and source in ('typed', 'worked_out') and message_id is null);

-- It runs as the person who is signed in, so it can do nothing that they couldn't do themselves: every table's own
-- rules still decide. The list below only says which row a change is about.
create function public.save_changes(changes jsonb) returns void language plpgsql security invoker set search_path = '' as $$
declare
  one_of jsonb := '{
    "accounts": ["id"], "balances": ["id"], "entries": ["id"], "corrections": ["entry_id"], "entry_categories": ["entry_id"],
    "shops": ["name"], "categories": ["name"], "investments": ["id"], "investment_moves": ["id"],
    "investment_values": ["investment_id", "checked_on"], "expected": ["id"], "card_bills": ["card_id", "billed_on", "currency"],
    "card_fee_rules": ["id"], "card_fee_years": ["id"], "card_fee_choices": ["entry_id"], "settings": ["user_id"], "questions": ["id"]}';
  change jsonb;
  target text;
  given jsonb;
  columns text[];
  names text;
  same text;
  is_new boolean;
begin
  if jsonb_typeof(changes) <> 'array' or jsonb_array_length(changes) > 5000 then raise exception 'not a list of changes'; end if;
  for change in select value from jsonb_array_elements(changes) loop
    target := change ->> 'table';
    given := change -> 'row';
    if target is null or not one_of ? target then raise exception 'unknown table'; end if;

    -- Categories go by name, because two phones may add the same one at the same time.
    if given ? 'category' then
      insert into public.categories (name) select given ->> 'category' where given ->> 'category' is not null on conflict (user_id, name) do nothing;
      given := given - 'category' || jsonb_build_object('category_id',
        (select id from public.categories where user_id = (select auth.uid()) and name = given ->> 'category'));
    end if;

    -- Only real columns, and never the owner: that is always the person who is signed in.
    select array_agg(a.attname::text order by a.attnum) into columns from pg_catalog.pg_attribute a
      where a.attrelid = format('public.%I', target)::regclass and a.attnum > 0 and not a.attisdropped
        and a.attname <> 'user_id' and given ? a.attname::text;
    if columns is null then raise exception 'nothing to change'; end if;
    names := (select string_agg(format('%I', c), ', ') from unnest(columns) c);

    if change ->> 'do' = 'delete' then
      execute format('delete from public.%I t using jsonb_populate_record(null::public.%I, $1) g where t.user_id = (select auth.uid()) and %s',
        target, target, (select string_agg(format('t.%I is not distinct from g.%I', c, c), ' and ') from unnest(columns) c)) using given;
      continue;
    end if;

    -- "add" leaves a row that is there already as it is. "put" changes it.
    if change ->> 'do' = 'add' then
      execute format('insert into public.%I (%s) select %s from jsonb_populate_record(null::public.%I, $1) on conflict do nothing', target, names, names, target) using given;
    elsif change ->> 'do' = 'put' then
      if target = 'settings' then given := given || jsonb_build_object('user_id', (select auth.uid())); end if;
      select string_agg(format('t.%I = g.%I', c, c), ' and ') into same from jsonb_array_elements_text(one_of -> target) c;
      -- What was corrected before stays corrected.
      execute format('update public.%I t set %s from jsonb_populate_record(null::public.%I, $1) g where t.user_id = (select auth.uid()) and %s',
        target,
        (select string_agg(case when target = 'corrections' and c = 'changed'
          then 'changed = array(select distinct unnest(t.changed || g.changed))' else format('%I = g.%I', c, c) end, ', ') from unnest(columns) c
          where not one_of -> target ? c or columns <@ array(select jsonb_array_elements_text(one_of -> target))),
        target, same) using given;
      get diagnostics is_new = row_count;
      is_new := not is_new;
      if is_new and target <> 'questions' then
        execute format('insert into public.%I (%s) select %s from jsonb_populate_record(null::public.%I, $1)', target, names, names, target) using given;
      end if;
    else
      raise exception 'unknown change';
    end if;
  end loop;
end $$;
revoke all on function public.save_changes(jsonb) from public, anon;
grant execute on function public.save_changes(jsonb) to authenticated;
