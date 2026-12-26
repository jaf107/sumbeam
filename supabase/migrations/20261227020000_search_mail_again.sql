-- The search now finds purchases in other currencies, so the last 90 days are searched once more.
-- Emails that are already saved are skipped, and what the person changed stays.
update public.gmail_connections set synced_to = null;
