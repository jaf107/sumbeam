-- New mail is still checked every three hours. While mail is waiting to be read, it goes on every minute, because Google
-- allows about 100 emails a minute. The app checks more often than that itself, so the schedule leaves it alone then. `isDue` in server/routes.ts has the same rule.
select cron.schedule('gmail-sync', '* * * * *', $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/gmail/cron',
    headers := jsonb_build_object('x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'gmail_cron')),
    timeout_milliseconds := 120000)
  where exists (select 1 from public.gmail_connections where last_error is distinct from 'reconnect'
      and (unfinished and checked_at < now() - interval '50 seconds' or checked_at is null or checked_at < now() - interval '3 hours'))
    and exists (select 1 from vault.decrypted_secrets where name = 'project_url')
$$);

-- The list of past runs would otherwise only grow.
select cron.schedule('forget-old-runs', '30 21 * * *', 'delete from cron.job_run_details where end_time < now() - interval ''7 days''');
