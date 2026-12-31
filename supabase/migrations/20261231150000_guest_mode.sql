-- Guest mode: someone who starts without an account keeps everything on the device (P3).

-- The day's rates are public numbers with nothing about any person, so a guest's device reads them with no sign-in.
grant select on public.rates to anon;
create policy "Everyone reads the rates" on public.rates for select to anon using (true);

-- A guest who connects Gmail gets an anonymous sign-in, only so our server can swap their Google key (`/gmail/pass`,
-- which uses the database directly). It reaches no table, not even with rows in its own name.
do $$
declare
  t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format(
      'create policy no_guests on public.%I as restrictive for all to authenticated
         using (not coalesce((auth.jwt() ->> ''is_anonymous'')::boolean, false))
         with check (not coalesce((auth.jwt() ->> ''is_anonymous'')::boolean, false))', t);
  end loop;
end $$;
