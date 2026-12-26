-- Undo after typing an account's first amount goes back to no amount at all. What a message said stays the server's.
grant delete on public.balances to authenticated;
create policy take_back_own on public.balances for delete to authenticated
  using (user_id = (select auth.uid()) and source in ('typed', 'worked_out'));
