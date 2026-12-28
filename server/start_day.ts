import type { Db } from './db.ts';
import type { Google } from './google.ts';
import { openGmail } from './sync.ts';

/** How far back emails are read: from the first of this month, for 90 days, for a year, or from a day the person picked. */
export type StartChoice = 'month' | 'quarter' | 'year' | 'day';
export interface Start { choice: StartChoice; from: Date }

const HOUR = 3_600_000;
const DHAKA = 6 * HOUR;
const MOST_YEARS = 3;

/** What the person asked for, as a moment. Undefined when it makes no sense, such as a day that hasn't come yet. */
export function readStart(asked: { choice?: unknown; day?: unknown }, now = new Date()): Start | undefined {
  const here = new Date(now.getTime() + DHAKA);
  const [year, month, date] = [here.getUTCFullYear(), here.getUTCMonth(), here.getUTCDate()];
  const at = (y: number, m: number, d: number) => new Date(Date.UTC(y, m, d) - DHAKA);
  switch (asked.choice) {
    case 'month': return { choice: 'month', from: at(year, month, 1) };
    case 'quarter': return { choice: 'quarter', from: at(year, month, date - 90) };
    case 'year': return { choice: 'year', from: at(year - 1, month, date) };
    case 'day': {
      const [, y, m, d] = /^(\d{4})-(\d\d)-(\d\d)$/.exec(String(asked.day)) ?? [];
      const from = at(Number(y), Number(m) - 1, Number(d));
      return from >= at(year - MOST_YEARS, month, date) && from <= now ? { choice: 'day', from } : undefined;
    }
  }
  return undefined;
}

/** How many emails from before the ones already read would be looked at. */
export async function countOlder(db: Db, google: Google, userId: string, from: Date): Promise<number | undefined> {
  const [row] = await db.query<{ covered_from: Date | string | null }>('select covered_from from public.gmail_connections where user_id = $1', [userId]);
  if (!row) return undefined;
  // Nothing was read yet, so all of it is the first reading.
  if (!row.covered_from || from >= new Date(row.covered_from)) return 0;
  const listed = await google.list(await openGmail(db, google, userId), from, new Date(row.covered_from));
  const known = await db.query<{ n: number }>(
    "select count(*)::int as n from public.messages where user_id = $1 and channel in ('email', 'sms') and external_id = any($2::text[])", [userId, listed]);
  return listed.length - known[0]!.n;
}

/** Saves the choice. The reading itself is done by the next runs. A later day removes nothing. */
export async function chooseStart(db: Db, google: Google, userId: string, start: Start): Promise<boolean> {
  const older = await countOlder(db, google, userId, start.from);
  if (older === undefined) return false;
  await db.query(
    `update public.gmail_connections set start_choice = $2, read_from = $3, unfinished = unfinished or $4::int > 0,
       older_since = case when $4 > 0 then now() end, older_until = case when $4 > 0 then covered_from end,
       older_total = nullif($4, 0), older_left = nullif($4, 0)
     where user_id = $1`, [userId, start.choice, start.from.toISOString(), older]);
  return true;
}

/**
 * Reads the emails from this day on once more, to find ones that were missed, such as before the reader knew a bank.
 * Saved emails are skipped by their Gmail id, so nothing counts twice, and what the person changed or deleted stays.
 * It never goes before the start day. The next runs do the reading.
 */
export async function readAgain(db: Db, userId: string, from: Date): Promise<'reading' | 'busy' | 'not_connected'> {
  const [row] = await db.query(
    `update public.gmail_connections set unfinished = true,
       synced_to = case when synced_to > greatest($2::timestamptz, read_from) then greatest($2::timestamptz, read_from) else synced_to end
     where user_id = $1 and (busy_until is null or busy_until < now()) returning 1`, [userId, from.toISOString()]);
  if (row) return 'reading';
  const [exists] = await db.query('select 1 from public.gmail_connections where user_id = $1', [userId]);
  return exists ? 'busy' : 'not_connected';
}

/** Where reading starts, when Gmail was last checked, and how far it got the last time the person went further back. */
export async function startStatus(db: Db, userId: string) {
  const [row] = await db.query<{ choice: StartChoice; day: string; checked: Date | string | null; reading: boolean; total: number | null; left: number; added: number; waiting: number }>(
    `select c.start_choice as choice, to_char(c.read_from at time zone 'Asia/Dhaka', 'YYYY-MM-DD') as day, c.checked_at as checked, c.unfinished as reading,
       c.older_total as total, c.older_left as left,
       (select count(*)::int from public.entries e where e.user_id = c.user_id and e.source = 'message'
          and e.created_at >= c.older_since and e.happened_at < c.older_until) as added,
       (select count(*)::int from public.questions q where q.user_id = c.user_id and q.answer is null and q.type <> 'new_account' and q.created_at >= c.older_since
          and exists (select 1 from public.messages m where m.user_id = q.user_id and m.received_at < c.older_until and strpos(q.key, m.id::text) > 0)) as waiting
     from public.gmail_connections c where c.user_id = $1`, [userId]);
  if (!row) return null;
  const { choice, day, checked, reading, total, left, added, waiting } = row;
  return { choice, day, checked: checked && new Date(checked).toISOString(), reading, older: total ? { total, left, added, waiting } : null };
}
