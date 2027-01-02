-- Turning sync off on every device deletes the locked copy (P11). Until now only deleting the account removed it.
-- `server/account.ts` deletes it, and checks the proof.

-- The SHA-256 of a proof that only the person's data key makes. A sign-in alone is not enough to delete the copy, as
-- with `key_check`: someone with a stolen sign-in can read this hash, but can't make the proof from it.
alter table public.locked_keys add column delete_check text;

-- As before, and the delete check can't be replaced either. A row from before this migration takes the first it is given.
create or replace function private.keep_data_key() returns trigger language plpgsql set search_path = '' as $$
begin
  if old.key_check is not null and new.key_check is distinct from old.key_check
    or old.delete_check is not null and new.delete_check is distinct from old.delete_check then
    raise exception 'locked with another data key' using errcode = '42501';
  end if;
  return new;
end $$;
