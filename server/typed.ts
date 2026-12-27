import type { Db } from './db.ts';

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

const DAY = 86_400_000;
const time = (moment: Date | string) => new Date(moment).getTime();

/**
 * An entry the person typed and the bank's later message about it are one payment. The message's entry stays, because
 * later copies of the message find it again, and it takes over what the person wrote.
 *
 * It has to be the same account and amount, at most a day apart. Someone who types a payment after its message came has
 * seen that entry, so then it is a second payment.
 */
export async function joinTyped(tx: Db, userId: string): Promise<void> {
  const typed = await tx.query<Row & { party: string | null; note: string | null; label: string | null; category: string | null }>(
    `select e.id, e.kind, e.from_account, e.to_account, coalesce(e.taka_minor, e.amount_minor) as taka, e.happened_at as at, e.created_at as known_at,
       e.party, e.note, e.label, (select c.name from public.entry_categories ec join public.categories c on c.id = ec.category_id where ec.entry_id = e.id limit 1) as category
     from public.shown_entries e where e.user_id = $1 and e.source = 'manual' and e.deleted_at is null and not e.already_counted and e.currency = 'BDT'
     order by e.created_at, e.id`, [userId]);
  if (!typed.length) return;
  const read = await tx.query<Row>(
    `select e.id, e.kind, e.from_account, e.to_account, coalesce(e.taka_minor, e.amount_minor) as taka, e.happened_at as at,
       (select min(m.created_at) from public.entry_messages em join public.messages m on m.id = em.message_id where em.entry_id = e.id) as known_at
     from public.shown_entries e where e.user_id = $1 and e.source = 'message' and e.deleted_at is null and (e.currency = 'BDT' or e.taka_minor is not null)`, [userId]);

  // What was typed on an account before it was merged still names the old one.
  const finalId = finalAccount(await tx.query<{ id: string; merged_into: string | null }>('select id, merged_into from public.accounts where user_id = $1', [userId]));
  for (const row of [...typed, ...read]) {
    row.from_account = row.from_account && finalId(row.from_account);
    row.to_account = row.to_account && finalId(row.to_account);
  }

  const free = new Set(read);
  for (const mine of typed) {
    const [theirs] = [...free].filter((e) => isSamePayment(mine, e))
      .sort((a, b) => Math.abs(time(a.at) - time(mine.at)) - Math.abs(time(b.at) - time(mine.at)) || time(a.known_at) - time(b.known_at));
    if (!theirs) continue;
    free.delete(theirs);

    // A name that only repeats the category says less than the shop in the message.
    const name = mine.party && mine.party !== mine.category ? mine.party : null;
    // The message may know only one side of a move. The person knew both.
    const knowsMore = mine.from_account !== theirs.from_account || mine.to_account !== theirs.to_account;
    const changed = [...(name ? ['party'] : []), ...(mine.note ? ['note'] : []), ...(mine.label ? ['label'] : []), ...(knowsMore ? ['kind', 'from_account', 'to_account'] : [])];
    await tx.query(
      `insert into public.corrections (entry_id, user_id, changed, party, note, label, kind, from_account, to_account, was_expected, paid_back_minor)
       select $2, $1, $4, $5, $6, $7, $8, $9, $10, coalesce(c.was_expected, false), coalesce(c.paid_back_minor, 0)
       from public.entries e left join public.corrections c on c.entry_id = e.id where e.id = $3
       on conflict (entry_id) do nothing`,
      [userId, theirs.id, mine.id, changed, name, mine.note || null, mine.label, ...(knowsMore ? [mine.kind, mine.from_account, mine.to_account] : [null, null, null])]);
    for (const table of ['card_fee_choices', 'entry_categories']) {
      await tx.query(`update public.${table} set entry_id = $2 where entry_id = $1 and not exists (select 1 from public.${table} where entry_id = $2)`, [mine.id, theirs.id]);
    }
    for (const table of ['investment_moves', 'expected_times']) await tx.query(`update public.${table} set entry_id = $2 where entry_id = $1`, [mine.id, theirs.id]);
    await tx.query('delete from public.entries where id = $1 and user_id = $2', [mine.id, userId]);
  }
}

function isSamePayment(mine: Row, theirs: Row): boolean {
  if (mine.taka !== theirs.taka || time(theirs.known_at) <= time(mine.known_at)) return false;
  if (Math.abs(time(mine.at) - time(theirs.at)) > 1.5 * DAY) return false; // a typed day has no time, so it says noon
  const sameFrom = mine.from_account === theirs.from_account, sameTo = mine.to_account === theirs.to_account;
  if (sameFrom && sameTo) return true;
  const isMove = mine.from_account !== null && mine.to_account !== null;
  return isMove && ((sameFrom && theirs.to_account === null) || (sameTo && theirs.from_account === null));
}

/** Follows merged accounts to the one that is still in the list. */
export function finalAccount(rows: { id: string; merged_into: string | null }[]): (id: string) => string {
  const next = new Map(rows.map((r) => [r.id, r.merged_into]));
  return (id) => {
    const seen = new Set<string>();
    while (next.get(id) && !seen.has(id)) {
      seen.add(id);
      id = next.get(id)!;
    }
    return id;
  };
}
