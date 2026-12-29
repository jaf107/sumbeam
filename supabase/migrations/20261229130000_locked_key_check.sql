-- Guards for sync, from a security review on 29 December. Before this, any signed-in device could replace or delete the
-- person's locked key, and delete their locked changes. The app checked first, but another device could slip in between.

-- A fingerprint of the data key: HKDF-SHA256 of the key with the label "sumbeam key check". It shows which key locked a
-- row, but nothing can be opened with it. Rows from before this migration have none.
alter table public.locked_keys add column key_check text;
alter table public.locked_changes add column key_check text;
-- Every new or changed row has one. "not valid" leaves the rows from before as they are.
alter table public.locked_keys add constraint has_key_check check (key_check is not null) not valid;
alter table public.locked_changes add constraint has_key_check check (key_check is not null) not valid;

-- The locked key may be locked again with another way back in, but never replaced by another data key. A row from
-- before this migration takes the first fingerprint it is given.
create function private.keep_data_key() returns trigger language plpgsql set search_path = '' as $$
begin
  if old.key_check is not null and new.key_check is distinct from old.key_check then
    raise exception 'locked with another data key' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger keep_data_key before update on public.locked_keys for each row execute function private.keep_data_key();

-- Nobody deletes a locked key or a locked change from a device. Deleting the account still removes them.
revoke delete on public.locked_changes, public.locked_keys from authenticated;
