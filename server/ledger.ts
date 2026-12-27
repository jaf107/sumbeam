import type { Db } from './db.ts';
import { bankNames, domainOf, nameAccounts, nameFor, type BankNames } from './names.ts';
import { match, read, readerVersion, type Account, type Entry, type Message, type Question, type ReadResult } from './reader.ts';
import type { Seal } from './seal.ts';
import { finalAccount, joinTyped } from './typed.ts';
import { keptPieces } from './why.ts';

/**
 * Rebuilds a person's entries and inbox questions from what was read in their messages. Safe to run any number of times,
 * because the person's corrections are kept in their own table and never touched.
 */
export async function rebuild(db: Db, seal: Seal, userId: string): Promise<{ entries: number; questions: number }> {
  await readAgain(db, seal, userId);
  return await db.transaction(async (tx) => {
    // One rebuild at a time for each person.
    await tx.query('select pg_advisory_xact_lock(hashtextextended($1, 0))', [userId]);
    const banks = await bankNames(tx, userId);
    await nameAccounts(tx, userId, banks);
    const accounts = joinMerged(await tx.query<AccountRow>(
      `select id, name, type, tails, senders, aliases, merged_into, case when status <> 'open' then coalesce(status_at, created_at) end as gone_at
       from public.accounts where user_id = $1 order by created_at, id`, [userId]));
    const rows = await tx.query<{ id: string; channel: string; sender: string; received_at: Date | string; result: ReadResult }>(
      `select m.id, m.channel, m.sender, m.received_at, r.result from public.messages m join public.readings r on r.message_id = m.id
       where m.user_id = $1`, [userId]);
    const messages: Message[] = rows.map((r) => ({ id: r.id, channel: r.channel, sender: r.sender, receivedAt: new Date(r.received_at).toISOString(), result: withShop(r.result, r.sender, banks) }));

    const result = match(messages, accounts);
    const known = new Set(accounts.map((a) => a.id));
    const onKnown = result.entries.filter((e) => known.has(e.from ?? '') || known.has(e.to ?? ''));
    const gone = new Map(accounts.flatMap((a) => (a.gone_at ? [[a.id, new Date(a.gone_at).toISOString()] as const] : [])));
    const results = new Map(messages.map((m) => [m.id, m.result]));
    const receivedAt = new Map(messages.map((m) => [m.id, m.receivedAt]));
    // An account the person removed keeps its old entries, but nothing new appears on it.
    const entries = onKnown.filter((e) => ![e.from, e.to].filter((id) => known.has(id ?? '')).every((id) => gone.has(id!) && receivedAt.get(e.id)! > gone.get(id!)!));
    const kept = new Set(entries.map((e) => e.id));

    // An earlier copy of a message can arrive late and become the entry's first message. Keep the same row.
    const before = await tx.query<{ key: string; message: string }>(
      `select e.key, em.message_id as message from public.entry_messages em join public.entries e on e.id = em.entry_id
       where em.user_id = $1 and e.key is not null`, [userId]);
    const keys = new Set(before.map((b) => b.key));
    const leaving = new Map(before.filter((b) => !kept.has(b.key)).map((b) => [b.message, b.key]));
    const renamed = new Set<string>();
    for (const e of entries) {
      if (keys.has(e.id)) continue;
      const old = e.messages.map((id) => leaving.get(id)).find((key) => key && !renamed.has(key));
      if (!old) continue;
      renamed.add(old);
      await tx.query('update public.entries set key = $3 where user_id = $1 and key = $2 and not exists (select 1 from public.entries where user_id = $1 and key = $3)', [userId, old, e.id]);
    }

    // All in one go: the server has two seconds of computing time, and a question for each entry would use them up.
    const own = (id?: string) => (id && known.has(id) ? id : null);
    const saved = await tx.query<{ id: string; key: string }>(
      `insert into public.entries (user_id, key, kind, from_account, to_account, outside_tail, amount_minor, currency, taka_minor, taka_is_rough, happened_at, arrived_at, party, note)
       select $1, e.* from jsonb_to_recordset($2::text::jsonb) as e(key uuid, kind text, from_account uuid, to_account uuid, outside_tail text,
         amount_minor bigint, currency text, taka_minor bigint, taka_is_rough boolean, happened_at timestamptz, arrived_at timestamptz, party text, note text)
       on conflict (user_id, key) do update set kind = excluded.kind, from_account = excluded.from_account, to_account = excluded.to_account,
         outside_tail = excluded.outside_tail, amount_minor = excluded.amount_minor, currency = excluded.currency, taka_minor = excluded.taka_minor, taka_is_rough = excluded.taka_is_rough,
         happened_at = excluded.happened_at, arrived_at = excluded.arrived_at, party = excluded.party, note = excluded.note
       returning id, key`,
      [userId, JSON.stringify(entries.map((e) => ({
        key: e.id, kind: e.kind, from_account: own(e.from), to_account: own(e.to),
        outside_tail: [e.from, e.to].find((id) => id?.startsWith('ext:'))?.slice(4), amount_minor: e.amount.minor, currency: e.amount.currency,
        taka_minor: e.taka, taka_is_rough: e.isRough ?? false, happened_at: e.at, arrived_at: e.arrivedAt, party: e.party, note: e.note,
      })))]);
    const rowOf = new Map(saved.map((row) => [row.key, row.id]));
    const ids = saved.map((row) => row.id);
    const links = JSON.stringify(entries.flatMap((e) => e.messages.map((id) => ({ entry: rowOf.get(e.id), message: id, tails: tailsIn(results.get(id)!) }))));
    await tx.query(
      `delete from public.entry_messages em where em.entry_id = any($1::uuid[]) and not exists (
         select 1 from jsonb_to_recordset($2::text::jsonb) as l(entry uuid, message uuid) where l.entry = em.entry_id and l.message = em.message_id)`, [ids, links]);
    await tx.query(
      `insert into public.entry_messages (user_id, entry_id, message_id, tails)
       select $1, l.entry, l.message, l.tails from jsonb_to_recordset($2::text::jsonb) as l(entry uuid, message uuid, tails text[])
       on conflict (entry_id, message_id) do update set tails = excluded.tails where entry_messages.tails <> excluded.tails`, [userId, links]);
    await keepPersonsWork(tx, userId, ids);
    await saveBalances(tx, userId, accounts, entries);
    await tx.query("delete from public.entries where user_id = $1 and source = 'message' and not (id = any($2::uuid[]))", [userId, ids]);

    await joinTyped(tx, userId);

    // Nothing is asked about an entry the person deleted.
    const deleted = await tx.query<{ key: string }>(
      'select e.key from public.entries e join public.corrections c on c.entry_id = e.id where e.user_id = $1 and c.deleted_at is not null', [userId]);
    for (const { key } of deleted) kept.delete(key);
    const about = (q: Question) => 'entries' in q ? q.entries : 'entry' in q ? [q.entry] : 'purchase' in q ? [q.purchase, ...q.parts] : [];

    const answered = new Set((await tx.query<{ key: string }>(
      "select key from public.questions where user_id = $1 and type = 'new_account' and answer is not null", [userId])).map((q) => q.key));
    const questions = [
      ...stillShared(result.questions, await answeredParts(tx, userId)).filter((q) => about(q).every((id) => kept.has(id)) && !('account' in q && gone.has(q.account))).map((q) => ({ key: questionKey(q), type: q.type as string, detail: q as object })),
      ...unknownAccounts(result.entries.filter((e) => !onKnown.includes(e) && !results.get(e.id)?.reading?.isCash), messages, answered, banks),
      ...result.ignored.filter((i) => i.unclear).map((i) => ({ key: `unclear:${i.message}`, type: 'unclear', detail: { message: i.message, why: i.why, ...whereFrom(i.message, messages, accounts) } })),
    ];
    await tx.query(
      `insert into public.questions (user_id, key, type, detail)
       select $1, q.key, q.type, q.detail from jsonb_to_recordset($2::text::jsonb) as q(key text, type text, detail jsonb)
       on conflict (user_id, key) do update set detail = excluded.detail`, [userId, JSON.stringify([...new Map(questions.map((q) => [q.key, q])).values()])]);
    // An answered question stays, so the answer still counts and can be undone.
    await tx.query('delete from public.questions where user_id = $1 and answer is null and not (key = any($2::text[]))', [userId, questions.map((q) => q.key)]);
    return { entries: entries.length, questions: questions.length };
  });
}

/** A receipt paid in cash comes from the shop itself, so its sender says who was paid. */
function withShop(result: ReadResult, sender: string, banks: BankNames): ReadResult {
  if (!result.reading?.isCash || result.reading.party || !sender) return result;
  return { ...result, reading: { ...result.reading, party: nameFor(sender, false, banks) } };
}

/** The last digits of every account the message shows, the person's own or not. */
function tailsIn({ reading }: ReadResult): string[] {
  return [...new Set([reading?.fromTail, reading?.toTail].filter((tail) => tail !== undefined))];
}

interface AccountRow extends Account {
  gone_at: Date | string | null;
  merged_into: string | null;
}

/** An account that was merged into another one is gone from the list, and its messages are about that other one. */
function joinMerged(rows: AccountRow[]): AccountRow[] {
  const finalId = finalAccount(rows);
  return rows.filter((row) => !row.merged_into).map((row) => {
    const parts = [row, ...rows.filter((r) => r.merged_into && finalId(r.id) === row.id)];
    const all = (field: 'tails' | 'senders' | 'aliases') => [...new Set(parts.flatMap((p) => p[field] ?? []))];
    return { ...row, tails: all('tails'), senders: all('senders'), aliases: all('aliases') };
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
  }
}

/** What the banks said is left. Never for a card, because a card's message states its limit, which isn't the person's money. */
async function saveBalances(tx: Db, userId: string, accounts: Account[], entries: Entry[]) {
  const cards = new Set(accounts.filter((a) => a.type === 'card').map((a) => a.id));
  // A balance of zero is almost always a field the bank left blank.
  const stated = entries.flatMap((e) => e.stated).filter((s) => !cards.has(s.account) && s.minor > 0);
  await tx.query("delete from public.balances where user_id = $1 and source = 'message'", [userId]);
  await tx.query(
    `insert into public.balances (user_id, account_id, amount_minor, currency, confirmed_at, source, message_id)
     select $1, s.account, s.minor, s.currency, s.at, 'message', s.message
     from jsonb_to_recordset($2::text::jsonb) as s(account uuid, minor bigint, currency text, at timestamptz, message uuid)
     on conflict do nothing`, [userId, JSON.stringify(stated)]);
}

/** Which message a question is about, for one the reader couldn't understand. */
function whereFrom(id: string, messages: Message[], accounts: Account[]) {
  const message = messages.find((m) => m.id === id)!;
  const sender = message.sender.toLowerCase();
  const account = accounts.find((a) => a.senders?.some((s) => sender.includes(s.toLowerCase())));
  return { channel: message.channel, sender: message.sender, at: message.receivedAt, account: account?.id };
}

/** People who sent their part and were asked about already. One more of them may send theirs later. */
async function answeredParts(tx: Db, userId: string): Promise<Set<string>> {
  const rows = await tx.query<{ part: string }>(
    `select jsonb_array_elements_text(detail -> 'parts') as part from public.questions
     where user_id = $1 and type = 'shared_payment' and answer is not null`, [userId]);
  return new Set(rows.map((r) => r.part));
}

/** Leaves out the parts that were answered. When one new part is left, it is an ordinary question about one person. */
function stillShared(questions: Question[], answered: Set<string>): Question[] {
  return questions.flatMap((q): Question[] => {
    if (q.type !== 'shared_payment') return [q];
    const parts = q.parts.filter((id) => !answered.has(id));
    if (parts.length > 1) return [{ ...q, parts }];
    return parts.map((entry) => ({ type: 'possible_payback', entry, purchases: [q.purchase] }));
  });
}

function questionKey(q: Question): string {
  if (q.type === 'missing_money') return `${q.type}:${q.account}:${q.currency}:${q.after}:${q.before}:${q.minor}`;
  if (q.type === 'possible_payback') return `${q.type}:${q.entry}`;
  if (q.type === 'shared_payment') return `${q.type}:${q.purchase}:${[...q.parts].sort().join(',')}`;
  return `${q.type}:${[...q.entries].sort().join(',')}`;
}

/** Cards and accounts that messages mention but the person has not added. Asked once each. */
function unknownAccounts(entries: Entry[], messages: Message[], answered: Set<string>, banks: BankNames) {
  const seen = new Map<string, NewAccount>();
  const byId = new Map(messages.map((m) => [m.id, m]));
  for (const e of entries) {
    const side = e.kind === 'money_in' || e.kind === 'transfer_in' || e.kind === 'refund' || !e.from ? e.to : e.from;
    const tail = side?.slice(4) ?? '';
    // Two messages can tell about one payment, such as a bank's and a card's about a bill. Only the one that is about this
    // account says what it is.
    const own = e.messages.map((id) => byId.get(id)!).find((m) => isAbout(m, tail)) ?? byId.get(e.id)!;
    const { sender } = own;
    const isCard = (isAbout(own, tail) && own.result.reading?.isCard) || false;
    const key = `new_account:${tail || sender}`;
    const found = seen.get(key) ?? { key, type: 'new_account', detail: { tail, sender, messages: 0, newest: e.id, name: nameFor(sender, isCard, banks), isCard } };
    found.detail.messages += e.messages.length;
    // The app looks for this after someone pastes an SMS about an account it doesn't know yet.
    for (const id of e.messages) if (byId.get(id)!.receivedAt > byId.get(found.detail.newest)!.receivedAt) found.detail.newest = id;
    if (isCard && !found.detail.isCard) Object.assign(found.detail, { isCard, name: nameFor(sender, isCard, banks) }); // one message may not say so
    seen.set(key, found);
  }
  return joinEndings([...seen.values()], answered, (id) => byId.get(id)!.receivedAt);
}

/** Whether a message is about the account ending in `tail`, and doesn't only name it as the other side. */
function isAbout({ result: { reading } }: Message, tail: string): boolean {
  const own = reading?.direction === 'out' ? reading.fromTail : reading?.toTail;
  return own ? own.endsWith(tail) || tail.endsWith(own) : tail === '';
}

interface NewAccount {
  key: string;
  type: string;
  detail: { tail: string; sender: string; messages: number; newest: string; name: string; isCard: boolean };
}

/** Some messages show three digits of an account and others four. From one sender, "234" and "1234" are one account. */
function joinEndings(found: NewAccount[], answered: Set<string>, arrived: (message: string) => string): NewAccount[] {
  const domain = (n: NewAccount) => domainOf(n.detail.sender);
  const gone = new Set<NewAccount>();
  for (const short of found) {
    const { tail } = short.detail;
    const fits = found.filter((n) => tail && n !== short && n.detail.tail.length > tail.length && n.detail.tail.endsWith(tail) && domain(n) === domain(short));
    if (fits.length !== 1) continue; // it could be either, so the person decides
    const [long] = fits as [NewAccount];
    long.detail.messages += short.detail.messages;
    if (arrived(short.detail.newest) > arrived(long.detail.newest)) long.detail.newest = short.detail.newest;
    if (short.detail.isCard && !long.detail.isCard) Object.assign(long.detail, { isCard: true, name: short.detail.name });
    // Someone who answered about it already isn't asked again.
    if (answered.has(short.key) && !answered.has(long.key)) long.key = short.key;
    gone.add(short);
  }
  return found.filter((n) => !gone.has(n));
}
