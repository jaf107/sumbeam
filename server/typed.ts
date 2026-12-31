import type { Db } from './db.ts';
import { pairTyped } from './reader.ts';

interface Row {
  id: string;
  kind: string;
  from_account: string | null;
  to_account: string | null;
  taka: string;
  at: Date | string;
  /** When the person typed it, or when its first message was saved. */
  known_at: Date | string;
}

/**
 * An entry the person typed and the bank's later message about it are one payment. The message's entry stays, because
 * later copies of the message find it again, and it takes over what the person wrote.
 * `reader/lib/src/typed.dart` decides which entries are one payment; this file only reads and writes the rows.
 */
export async function joinTyped(tx: Db, userId: string): Promise<void> {
  const typed = await tx.query<Row & { party: string | null; note: string | null; label: string | null; category: string | null }>(
    `select e.id, e.kind, e.from_account, e.to_account, coalesce(e.taka_minor, e.amount_minor) as taka, e.happened_at as at, e.created_at as known_at,
       e.party, e.note, e.label, (select c.name from public.entry_categories ec join public.categories c on c.id = ec.category_id where ec.entry_id = e.id order by ec.is_rest desc limit 1) as category
     from public.shown_entries e where e.user_id = $1 and e.source = 'manual' and e.deleted_at is null and not e.already_counted and e.currency = 'BDT'
     order by e.created_at, e.id`, [userId]);
  if (!typed.length) return;
  const read = await tx.query<Row>(
    `select e.id, e.kind, e.from_account, e.to_account, coalesce(e.taka_minor, e.amount_minor) as taka, e.happened_at as at,
       (select min(m.created_at) from public.entry_messages em join public.messages m on m.id = em.message_id where em.entry_id = e.id) as known_at
     from public.shown_entries e where e.user_id = $1 and e.source = 'message' and e.deleted_at is null and (e.currency = 'BDT' or e.taka_minor is not null)`, [userId]);

  const accounts = await tx.query<{ id: string; merged_into: string | null }>('select id, merged_into from public.accounts where user_id = $1', [userId]);
  const iso = (at: Date | string) => new Date(at).toISOString();
  const rows = (list: Row[]) => list.map((r) => ({ ...r, at: iso(r.at), known_at: iso(r.known_at) }));
  for (const pair of pairTyped({ typed: rows(typed), read: rows(read), accounts })) {
    await tx.query(
      `insert into public.corrections (entry_id, user_id, changed, party, note, label, kind, from_account, to_account, was_expected, paid_back_minor)
       select $2, $1, $4, $5, $6, $7, $8, $9, $10, coalesce(c.was_expected, false), coalesce(c.paid_back_minor, 0)
       from public.entries e left join public.corrections c on c.entry_id = e.id where e.id = $3
       on conflict (entry_id) do nothing`,
      [userId, pair.read, pair.typed, pair.changed, pair.party, pair.note, pair.label, pair.kind, pair.from_account, pair.to_account]);
    for (const table of ['card_fee_choices', 'entry_categories']) {
      await tx.query(`update public.${table} set entry_id = $2 where entry_id = $1 and not exists (select 1 from public.${table} where entry_id = $2)`, [pair.typed, pair.read]);
    }
    for (const table of ['investment_moves', 'expected_times']) await tx.query(`update public.${table} set entry_id = $2 where entry_id = $1`, [pair.typed, pair.read]);
    await tx.query(`update public.entry_categories set linked_entry_id = nullif($2::uuid, entry_id) where user_id = $3 and linked_entry_id = $1`, [pair.typed, pair.read, userId]);
    await tx.query('delete from public.entries where id = $1 and user_id = $2', [pair.typed, userId]);
  }
}
