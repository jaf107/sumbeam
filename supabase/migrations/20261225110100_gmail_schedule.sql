-- Checks for new mail every five minutes. Nothing is called until someone has connected Gmail and this project's own
-- address is saved, so a copy of the database never sends its secret to another project. Save it once, by hand:
--   select vault.create_secret('https://<project>.supabase.co', 'project_url');
create extension if not exists pg_cron;
create extension if not exists pg_net;

select vault.create_secret(replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), 'gmail_cron');

select cron.schedule('gmail-sync', '*/5 * * * *', $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/gmail/cron',
    headers := jsonb_build_object('x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'gmail_cron')),
    timeout_milliseconds := 120000)
  where exists (select 1 from public.gmail_connections where last_error is distinct from 'reconnect')
    and exists (select 1 from vault.decrypted_secrets where name = 'project_url')
$$);
