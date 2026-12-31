import type { Db } from './db.ts';
import { bankNames, nameAccounts } from './names.ts';
import { ledger, read, readerVersion, type ReadResult } from './reader.ts';
import type { Seal } from './seal.ts';
import { joinTyped } from './typed.ts';
import { keptPieces } from './why.ts';

/**
 * Rebuilds a person's entries and inbox questions from what was read in their messages. Safe to run any number of times,
 * because the person's corrections are kept in their own table and never touched. What to save is decided in
 * `reader/lib/src/ledger.dart`; this file only reads and writes the rows.
 */
export async function rebuild(db: Db, seal: Seal, userId: string): Promise<{ entries: number; questions: number }> {
  await readAgain(db, seal, userId);
  return await db.transaction(async (tx) => {
    // One rebuild at a time for each person.
    await tx.query('select pg_advisory_xact_lock(hashtextextended($1, 0))', [userId]);
    const banks = await bankNames(tx, userId);
    await nameAccounts(tx, userId, banks);
    const iso = (at: Date | string | null) => (at === null ? null : new Date(at).toISOString());
    const accounts = (await tx.query<{ id: string; name: string; type: string; tails: string[]; senders: string[]; aliases: string[]; merged_into: string | null; gone_at: Date | string | null; closed_at: Date | string | null; limit_kind: string | null }>(
      `select id, name, type, tails, senders, aliases, merged_into, limit_kind,
         case when status not in ('open', 'closed') then coalesce(status_at, created_at) end as gone_at,
         case when status = 'closed' then coalesce(status_at, created_at) end as closed_at
       from public.accounts where user_id = $1 order by created_at, id`, [userId])).map((a) => ({ ...a, gone_at: iso(a.gone_at), closed_at: iso(a.closed_at) }));
    const messages = (await tx.query<{ id: string; channel: string; sender: string; received_at: Date | string; result: ReadResult }>(
      `select m.id, m.channel, m.sender, m.received_at, r.result from public.messages m join public.readings r on r.message_id = m.id
       where m.user_id = $1`, [userId])).map((r) => ({ id: r.id, channel: r.channel, sender: r.sender, receivedAt: iso(r.received_at)!, result: r.result }));
    const answeredAccounts = (await tx.query<{ key: string }>(
      "select key from public.questions where user_id = $1 and type = 'new_account' and answer is not null", [userId])).map((q) => q.key);
    const shopAnswers = await sameShopAnswers(tx, userId);
    const shops = Object.fromEntries((await tx.query<{ name: string; category_id: string }>(
      'select name, category_id from public.shops where user_id = $1 and category_id is not null', [userId])).map((s) => [s.name.toUpperCase(), s.category_id]));
    // ponytail: every day's rate, about 10,000 rows a year; read only the days near foreign purchases if a rebuild gets slow.
    const rates = await tx.query<{ day: string; currency: string; taka: number }>('select day::text as day, currency, taka::float8 as taka from public.rates');
    const { entries, balances, questions, bills } = ledger({ messages, accounts, banks, answeredAccounts, answeredParts: await answeredParts(tx, userId), shops, shopAnswers, rates });
    const kept = new Set(entries.map((e) => e.key));

    // An earlier copy of a message can arrive late and become the entry's first message. Keep the same row.
    const before = await tx.query<{ key: string; message: string }>(
      `select e.key, em.message_id as message from public.entry_messages em join public.entries e on e.id = em.entry_id
       where em.user_id = $1 and e.key is not null`, [userId]);
    const keys = new Set(before.map((b) => b.key));
    const leaving = new Map(before.filter((b) => !kept.has(b.key)).map((b) => [b.message, b.key]));
    const renamed = new Set<string>();
    for (const e of entries) {
      if (keys.has(e.key)) continue;
      const old = e.messages.map((m) => leaving.get(m.message)).find((key) => key && !renamed.has(key));
      if (!old) continue;
      renamed.add(old);
      await tx.query('update public.entries set key = $3 where user_id = $1 and key = $2 and not exists (select 1 from public.entries where user_id = $1 and key = $3)', [userId, old, e.key]);
    }

    // All in one go: the server has two seconds of computing time, and a question for each entry would use them up.
    const saved = await tx.query<{ id: string; key: string }>(
      `insert into public.entries (user_id, key, kind, from_account, to_account, outside_tail, amount_minor, currency, taka_minor, taka_is_rough, happened_at, arrived_at, party, note, card_left)
       select $1, e.key, e.kind, e.from_account, e.to_account, e.outside_tail, e.amount_minor, e.currency, e.taka_minor, e.taka_is_rough, e.happened_at, e.arrived_at, e.party, e.note, e.card_left
       from jsonb_to_recordset($2::text::jsonb) as e(key uuid, kind text, from_account uuid, to_account uuid, outside_tail text,
         amount_minor bigint, currency text, taka_minor bigint, taka_is_rough boolean, happened_at timestamptz, arrived_at timestamptz, party text, note text, card_left jsonb)
       on conflict (user_id, key) do update set kind = excluded.kind, from_account = excluded.from_account, to_account = excluded.to_account,
         outside_tail = excluded.outside_tail, amount_minor = excluded.amount_minor, currency = excluded.currency, taka_minor = excluded.taka_minor, taka_is_rough = excluded.taka_is_rough,
         happened_at = excluded.happened_at, arrived_at = excluded.arrived_at, party = excluded.party, note = excluded.note, card_left = excluded.card_left
       returning id, key`,
      [userId, JSON.stringify(entries)]);
    const rowOf = new Map(saved.map((row) => [row.key, row.id]));
    const ids = saved.map((row) => row.id);
    const links = JSON.stringify(entries.flatMap((e) => e.messages.map((m) => ({ entry: rowOf.get(e.key), message: m.message, tails: m.tails }))));
    await tx.query(
      `delete from public.entry_messages em where em.entry_id = any($1::uuid[]) and not exists (
         select 1 from jsonb_to_recordset($2::text::jsonb) as l(entry uuid, message uuid) where l.entry = em.entry_id and l.message = em.message_id)`, [ids, links]);
    await tx.query(
      `insert into public.entry_messages (user_id, entry_id, message_id, tails)
       select $1, l.entry, l.message, l.tails from jsonb_to_recordset($2::text::jsonb) as l(entry uuid, message uuid, tails text[])
       on conflict (entry_id, message_id) do update set tails = excluded.tails where entry_messages.tails <> excluded.tails`, [userId, links]);
    await keepPersonsWork(tx, userId, ids);
    await tx.query("delete from public.balances where user_id = $1 and source = 'message'", [userId]);
    await tx.query(
      `insert into public.balances (user_id, account_id, amount_minor, currency, confirmed_at, source, message_id)
       select $1, s.account, s.minor, s.currency, s.at, 'message', s.message
       from jsonb_to_recordset($2::text::jsonb) as s(account uuid, minor bigint, currency text, at timestamptz, message uuid)
       on conflict do nothing`, [userId, JSON.stringify(balances)]);
    await tx.query("delete from public.entries where user_id = $1 and source = 'message' and not (id = any($2::uuid[]))", [userId, ids]);
    // A bill the person typed or skipped, or one from a locked file, is never changed. Neither is the month around it.
    await tx.query(
      `insert into public.card_bills (user_id, card_id, billed_on, due_on, amount_minor, minimum_minor, currency, message_id, came_by)
       select $1, b.card, b.billed_on, b.due_on, b.amount_minor, b.minimum_minor, b.currency, b.message, 'email'
       from jsonb_to_recordset($2::text::jsonb) as b(card uuid, billed_on date, due_on date, amount_minor bigint, minimum_minor bigint, currency text, message uuid)
       where not exists (select 1 from public.card_bills p where p.user_id = $1 and p.card_id = b.card and p.currency = b.currency
         and (p.came_by <> 'email' or p.skipped) and abs(p.billed_on - b.billed_on) < 25)
       on conflict (card_id, billed_on, currency) do update set due_on = excluded.due_on, amount_minor = excluded.amount_minor,
         minimum_minor = excluded.minimum_minor, message_id = excluded.message_id
       where card_bills.came_by = 'email' and not card_bills.skipped`, [userId, JSON.stringify(bills)]);

    await joinTyped(tx, userId);

    // Nothing is asked about an entry the person deleted.
    const deleted = await tx.query<{ key: string }>(
      'select e.key from public.entries e join public.corrections c on c.entry_id = e.id where e.user_id = $1 and c.deleted_at is not null', [userId]);
    for (const { key } of deleted) kept.delete(key);
    const asked = questions.filter((q) => (q.about ?? []).every((id) => kept.has(id)));
    await tx.query(
      `insert into public.questions (user_id, key, type, detail)
       select $1, q.key, q.type, q.detail from jsonb_to_recordset($2::text::jsonb) as q(key text, type text, detail jsonb)
       on conflict (user_id, key) do update set detail = excluded.detail`, [userId, JSON.stringify([...new Map(asked.map((q) => [q.key, q])).values()])]);
    // An answered question stays, so the answer still counts and can be undone.
    await tx.query('delete from public.questions where user_id = $1 and answer is null and not (key = any($2::text[]))', [userId, asked.map((q) => q.key)]);
    return { entries: entries.length, questions: asked.length };
  });
}

const AGAIN_AT_ONCE = 40;
const isOld = 'r.reader_version < $2 and m.body is not null';

/** Whether some messages were read with older rules and still have their text. */
export async function hasOldReadings(db: Db, userId: string): Promise<boolean> {
  const [row] = await db.query(`select 1 from public.messages m join public.readings r on r.message_id = m.id where m.user_id = $1 and ${isOld} limit 1`, [userId, readerVersion]);
  return row !== undefined;
}

/**
 * Reads messages again when the rules have improved since. This works only while their text is still kept.
 * It does a few at a time, the newest first, and each time is saved by itself. All of them at once can take more computing time than the server has.
 */
async function readAgain(db: Db, seal: Seal, userId: string) {
  const old = await db.query<{ id: string; received_at: Date | string; body: string; shop: string | null }>(
    `select m.id, m.received_at, m.body, r.result->'reading'->>'party' as shop from public.messages m join public.readings r on r.message_id = m.id
     where m.user_id = $1 and ${isOld} order by m.received_at desc limit ${AGAIN_AT_ONCE}`, [userId, readerVersion]);
  if (!old.length) return;
  const again = await Promise.all(old.map(async (m) => {
    const text = await seal.open(m.body, userId).catch(() => undefined);
    if (text === undefined) return { id: m.id }; // the key was lost or changed, so what was read before stays
    const receivedAt = new Date(m.received_at).toISOString();
    const result = read(text, receivedAt);
    return { id: m.id, result, pieces: await keptPieces(seal, userId, text, receivedAt), was: m.shop?.toUpperCase(), shop: result.reading?.party?.toUpperCase() };
  }));
  // What the person said about a shop also counts for its better name.
  await db.query(
    `insert into public.shops (user_id, name, category_id)
     select distinct on (a.shop) $1::uuid, a.shop, s.category_id from jsonb_to_recordset($2::text::jsonb) as a(was text, shop text)
       join public.shops s on s.user_id = $1 and s.name = a.was where a.shop <> a.was order by a.shop, s.category_id nulls last
     on conflict (user_id, name) do nothing`, [userId, JSON.stringify(again)]);
  await db.query(
    `update public.readings r set result = coalesce(a.result, r.result), pieces = coalesce(a.pieces, r.pieces), reader_version = $2
     from jsonb_to_recordset($3::text::jsonb) as a(id uuid, result jsonb, pieces text) where r.message_id = a.id and r.user_id = $1`,
    [userId, readerVersion, JSON.stringify(again)]);
}

/** When two entries turn out to be one payment, what the person did on the entry that goes moves to the one that stays. */
async function keepPersonsWork(tx: Db, userId: string, staying: string[]) {
  const moves = await tx.query<{ from: string; to: string }>(
    `select distinct on (gone.entry_id) gone.entry_id as "from", stays.entry_id as "to"
     from public.entry_messages gone join public.entry_messages stays on stays.message_id = gone.message_id
     where gone.user_id = $1 and not (gone.entry_id = any($2::uuid[])) and stays.entry_id = any($2::uuid[])`, [userId, staying]);
  for (const { from, to } of moves) {
    for (const table of ['corrections', 'card_fee_choices', 'entry_categories']) {
      await tx.query(`update public.${table} set entry_id = $2 where entry_id = $1 and not exists (select 1 from public.${table} where entry_id = $2)`, [from, to]);
    }
    for (const table of ['investment_moves', 'expected_times']) await tx.query(`update public.${table} set entry_id = $2 where entry_id = $1`, [from, to]);
    // A part of a split that goes with the entry that went now goes with the one that stays, never with itself.
    await tx.query(`update public.entry_categories set linked_entry_id = nullif($2::uuid, entry_id) where user_id = $3 and linked_entry_id = $1`, [from, to, userId]);
  }
}

/**
 * The person's answers to "Are these one shop?" (C31): the name kept, or null for "Different shops". The kept name
 * takes the category one of the names had, unless it has one.
 */
async function sameShopAnswers(tx: Db, userId: string): Promise<Record<string, string | null>> {
  await tx.query(
    `insert into public.shops (user_id, name, category_id)
     select distinct on (upper(q.detail->>'keep')) $1, upper(q.detail->>'keep'), s.category_id
     from public.questions q cross join jsonb_array_elements(q.detail->'names') n
       join public.shops s on s.user_id = $1 and s.name = upper(n->>'name') and s.category_id is not null
     where q.user_id = $1 and q.type = 'same_shop' and q.answer->>'chose' = 'Same shop'
     order by upper(q.detail->>'keep'), s.name
     on conflict (user_id, name) do update set category_id = excluded.category_id where shops.category_id is null`, [userId]);
  const rows = await tx.query<{ key: string; keep: string | null }>(
    `select key, case when answer->>'chose' = 'Same shop' then detail->>'keep' end as keep from public.questions
     where user_id = $1 and type = 'same_shop' and answer is not null`, [userId]);
  return Object.fromEntries(rows.map((r) => [r.key, r.keep]));
}

/** People who sent their part and were asked about already. One more of them may send theirs later. */
async function answeredParts(tx: Db, userId: string): Promise<string[]> {
  const rows = await tx.query<{ part: string }>(
    `select jsonb_array_elements_text(detail -> 'parts') as part from public.questions
     where user_id = $1 and type = 'shared_payment' and answer is not null`, [userId]);
  return rows.map((r) => r.part);
}
