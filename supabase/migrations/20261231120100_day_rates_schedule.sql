-- Fetches the day's rates once a day, at 06:30 in Dhaka, after the public sources update. Like the Gmail schedule,
-- nothing is called until this project's own address is saved as `project_url`. The secret is its own, so turning off
-- Gmail later (docs/live-system.md, step 5) leaves this job alone.
create extension if not exists pg_cron;
create extension if not exists pg_net;

select vault.create_secret(replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), 'rates_cron');

select cron.schedule('day-rates', '30 0 * * *', $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/rates',
    headers := jsonb_build_object('x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'rates_cron')),
    timeout_milliseconds := 60000)
  where exists (select 1 from vault.decrypted_secrets where name = 'project_url')
$$);
