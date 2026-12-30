import type { Db } from './db.ts';
import type { Seal } from './seal.ts';

/**
 * The tables a device keeps (`app/lib/local/columns.dart`), without the ones that stay on each device or on the server:
 * sign-ins, the keys for Gmail and the Shortcut, and the day's rates, which each device reads by itself. `test/download.test.ts` checks this list against `columns.dart`.
 */
export const DOWNLOADED = [
  'accounts', 'balances', 'card_bills', 'card_fee_choices', 'card_fee_rules', 'card_fee_years', 'categories', 'corrections',
  'entries', 'entry_categories', 'entry_messages', 'expected', 'expected_times', 'investment_moves', 'investment_values',
  'investments', 'messages', 'questions', 'readings', 'settings', 'shops',
] as const;

/**
 * Everything of one person, for the one-time move to their device (docs/live-system.md, step 4). The message text and
 * the kept pieces are opened here, because the device can't open them without `MESSAGE_KEY`. Read in one transaction,
 * so the tables agree with each other. `unreadable` counts the texts that couldn't be opened; they arrive empty.
 */
export async function download(db: Db, seal: Seal, userId: string) {
  const tables = await db.transaction(async (tx) => {
    const all: Record<string, Record<string, unknown>[]> = {};
    for (const table of DOWNLOADED) {
      // The database writes the JSON, so dates, times and amounts arrive as PostgREST gives them to the app.
      const [row] = await tx.query<{ rows: Record<string, unknown>[] }>(
        `select coalesce(jsonb_agg(to_jsonb(t)), '[]') as rows from public.${table} t where t.user_id = $1`, [userId]);
      all[table] = row!.rows;
    }
    return all;
  });
  let unreadable = 0;
  const opened = async (sealed: unknown) => {
    if (typeof sealed !== 'string') return null;
    return await seal.open(sealed, userId).catch(() => { unreadable++; return null; });
  };
  for (const m of tables.messages!) m.body = await opened(m.body);
  for (const r of tables.readings!) r.pieces = await opened(r.pieces);
  return { tables, unreadable };
}
