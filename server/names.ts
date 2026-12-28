import type { Db } from './db.ts';
import type { Google } from './google.ts';
import { bankNames as pickBankNames, betterNames, readEmail } from './reader.ts';

/** Bank names by the part of the address after the @, because one bank writes from several addresses. */
export type BankNames = Record<string, string>;

/** What each bank calls itself in its emails. `reader/lib/src/account_names.dart` picks the name. */
export async function bankNames(db: Db, userId: string): Promise<BankNames> {
  const rows = await db.query<{ sender: string; name: string }>(
    "select distinct sender, sender_name as name from public.messages where user_id = $1 and channel = 'email' and sender_name <> ''", [userId]);
  return pickBankNames(rows);
}

const SENDERS_AT_ONCE = 5;

/** Emails saved before their sender's name was kept: opens one from each sender again to get it. Returns whether there were any. */
export async function findSenderNames(db: Db, google: Google, access: string, userId: string): Promise<boolean> {
  const senders = await db.query<{ sender: string; id: string }>(
    `select distinct on (sender) sender, external_id as id from public.messages
     where user_id = $1 and channel = 'email' and sender_name is null and external_id is not null order by sender, received_at desc limit ${SENDERS_AT_ONCE}`, [userId]);
  for (const { sender, id } of senders) {
    const mail = await google.message(access, id);
    const name = mail ? readEmail(mail, new Date(Number(mail.internalDate)).toISOString()).senderName : '';
    await db.query("update public.messages set sender_name = $3 where user_id = $1 and channel = 'email' and sender = $2 and sender_name is null", [userId, sender, name]);
  }
  return senders.length > 0;
}

/** Gives accounts that still have the name Sumbeam made from an address the bank's own name. A name the person chose stays. */
export async function nameAccounts(tx: Db, userId: string, banks: BankNames): Promise<void> {
  if (!Object.keys(banks).length) return;
  const accounts = await tx.query<{ id: string; name: string; first_name: string | null; tails: string[] }>(
    'select id, name, first_name, tails from public.accounts where user_id = $1', [userId]);
  for (const { id, name } of betterNames(accounts, banks)) {
    await tx.query('update public.accounts set name = $3 where user_id = $1 and id = $2', [userId, id, name]);
  }
}
