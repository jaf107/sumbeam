-- The few words that decided how a message was read, encrypted like its text. They stay when the text is deleted, so
-- the person can still see why an entry is there.
alter table public.readings add column pieces text;
