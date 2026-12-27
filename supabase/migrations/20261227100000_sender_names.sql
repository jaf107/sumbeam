-- The name a bank writes its emails under, such as "Sample Bank". Empty when there is only an address, and null for emails
-- saved before this. The next sync opens one email from each sender again to fill it in.
alter table public.messages add column sender_name text;
