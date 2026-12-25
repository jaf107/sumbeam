-- Checks for new mail every five minutes. Nothing is called until someone has connected Gmail.
create extension if not exists pg_cron;
create extension if not exists pg_net;

select vault.create_secret(replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), 'gmail_cron');

select cron.schedule('gmail-sync', '*/5 * * * *', $$
  select net.http_post(
    url := 'https://hldhyjcbtkscaoucfsmf.supabase.co/functions/v1/gmail/cron',
    headers := jsonb_build_object('x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'gmail_cron')),
    timeout_milliseconds := 120000)
  where exists (select 1 from public.gmail_connections where last_error is distinct from 'reconnect')
$$);
