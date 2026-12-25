import { match, type Entry, type Question } from '../src/match.ts';
import type { Account, Message } from '../src/types.ts';
import type { Db } from './db.ts';

/** Rebuilds a person's entries and inbox questions from their saved messages. Safe to run any number of times. */
export async function rebuild(db: Db, userId: string): Promise<{ entries: number; questions: number }> {
  return await db.transaction(async (tx) => {
    // One rebuild at a time for each person.
    await tx.query('select pg_advisory_xact_lock(hashtextextended($1, 0))', [userId]);
    const accounts = await tx.query<Account>('select id, name, type, tails, senders, aliases from public.accounts where user_id = $1 order by created_at, id', [userId]);
    const rows = await tx.query<{ id: string; channel: string; sender: string; received_at: Date | string; body: string }>(
      'select id, channel, sender, received_at, body from public.messages where user_id = $1', [userId]);
    const messages: Message[] = rows.map((r) => ({ id: r.id, channel: r.channel, sender: r.sender, receivedAt: new Date(r.received_at).toISOString(), text: r.body }));

    const result = match(messages, accounts);
    const known = new Set(accounts.map((a) => a.id));
    const entries = result.entries.filter((e) => known.has(e.from ?? '') || known.has(e.to ?? ''));
    const kept = new Set(entries.map((e) => e.id));

    // An earlier copy of a message can arrive late and become the entry's first message. Keep the same row.
    for (const e of entries) {
      await tx.query(
        `update public.entries set key = $2 where user_id = $1 and id = (
           select em.entry_id from public.entry_messages em join public.entries old on old.id = em.entry_id
           where em.user_id = $1 and em.message_id = any($3::uuid[]) and not (old.key = any($4::uuid[])) limit 1)
         and not exists (select 1 from public.entries where user_id = $1 and key = $2)`,
        [userId, e.id, e.messages, [...kept]]);
    }

    const ids: string[] = [];
    for (const e of entries) {
      const own = (id?: string) => (id && known.has(id) ? id : null);
      const outside = [e.from, e.to].find((id) => id?.startsWith('ext:'))?.slice(4) ?? null;
      const [row] = await tx.query<{ id: string }>(
        `insert into public.entries (user_id, key, kind, from_account, to_account, outside_tail, amount_minor, currency, taka_minor, happened_at, arrived_at, party, note)
         values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
         on conflict (user_id, key) do update set kind = excluded.kind, from_account = excluded.from_account, to_account = excluded.to_account,
           outside_tail = excluded.outside_tail, amount_minor = excluded.amount_minor, currency = excluded.currency, taka_minor = excluded.taka_minor,
           happened_at = excluded.happened_at, arrived_at = excluded.arrived_at, party = excluded.party, note = excluded.note
         returning id`,
        [userId, e.id, e.kind, own(e.from), own(e.to), outside, e.amount.minor, e.amount.currency, e.taka ?? null,
          new Date(e.at).toISOString(), e.arrivedAt ? new Date(e.arrivedAt).toISOString() : null, e.party ?? null, e.note ?? null]);
      ids.push(row!.id);
      await tx.query('delete from public.entry_messages where entry_id = $1 and not (message_id = any($2::uuid[]))', [row!.id, e.messages]);
      await tx.query(
        'insert into public.entry_messages (user_id, entry_id, message_id) select $1, $2, unnest($3::uuid[]) on conflict do nothing', [userId, row!.id, e.messages]);
    }
    await tx.query("delete from public.entries where user_id = $1 and source = 'message' and not (id = any($2::uuid[]))", [userId, ids]);

    const questions = [
      ...result.questions.filter((q) => !('entries' in q) || q.entries.every((id) => kept.has(id))).map((q) => ({ key: questionKey(q), type: q.type as string, detail: q as object })),
      ...unknownAccounts(result.entries, kept, messages),
      ...result.ignored.filter((i) => i.unclear).map((i) => ({ key: `unclear:${i.message}`, type: 'unclear', detail: { message: i.message, why: i.why } })),
    ];
    for (const q of questions) {
      await tx.query(
        `insert into public.questions (user_id, key, type, detail) values ($1, $2, $3, $4::text::jsonb)
         on conflict (user_id, key) do update set detail = excluded.detail`, [userId, q.key, q.type, JSON.stringify(q.detail)]);
    }
    // An answered question stays, so the answer still counts and can be undone.
    await tx.query('delete from public.questions where user_id = $1 and answer is null and not (key = any($2::text[]))', [userId, questions.map((q) => q.key)]);
    return { entries: entries.length, questions: questions.length };
  });
}

function questionKey(q: Question): string {
  if (q.type === 'missing_money') return `${q.type}:${q.account}:${q.currency}:${q.after}:${q.before}:${q.minor}`;
  if (q.type === 'possible_payback') return `${q.type}:${q.entry}`;
  return `${q.type}:${[...q.entries].sort().join(',')}`;
}

/** Cards and accounts that messages mention but the person has not added. Asked once each. */
function unknownAccounts(entries: Entry[], kept: Set<string>, messages: Message[]) {
  const seen = new Map<string, { key: string; type: string; detail: { tail: string; sender: string; messages: number } }>();
  const senders = new Map(messages.map((m) => [m.id, m.sender]));
  for (const e of entries) {
    if (kept.has(e.id)) continue;
    const side = e.kind === 'money_in' || e.kind === 'transfer_in' || e.kind === 'refund' || !e.from ? e.to : e.from;
    const tail = side?.slice(4) ?? '';
    const sender = senders.get(e.id) ?? '';
    const key = `new_account:${tail || sender}`;
    const found = seen.get(key) ?? { key, type: 'new_account', detail: { tail, sender, messages: 0 } };
    found.detail.messages += e.messages.length;
    seen.set(key, found);
  }
  return [...seen.values()];
}
