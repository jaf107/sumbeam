import type { Db } from './db.ts';
import type { Google } from './google.ts';
import { readEmail } from './reader.ts';

/** Bank names by the part of the address after the @, because one bank writes from several addresses. */
export type BankNames = Map<string, string>;

export const domainOf = (sender: string): string => sender.split('@').at(-1)!.toLowerCase();

/** A first name for an account, from who writes about it: "alerts@samplebank.com.bd" is "Samplebank", unless its emails carry a name. */
export function nameFor(sender: string, isCard: boolean, banks: BankNames = new Map()): string {
  const name = (sender.includes('@') && banks.get(domainOf(sender))) || nameFromAddress(sender);
  return isCard ? `${name} card` : name;
}

function nameFromAddress(sender: string): string {
  const parts = (sender.split('@')[1] ?? '').split('.');
  // Country endings come in two parts, such as com.bd.
  const endings = parts.at(-1)!.length === 2 && parts.length > 2 ? 2 : 1;
  const word = parts[parts.length - 1 - endings] || sender || 'New account';
  // A sender such as "bKash" is spelled as the company likes it, but the domain never is.
  return !sender.includes('@') ? word : word.length <= 4 ? word.toUpperCase() : word[0]!.toUpperCase() + word.slice(1);
}

/** What each bank calls itself in its emails. The shortest name wins, because the others add an app or a department. */
export async function bankNames(db: Db, userId: string): Promise<BankNames> {
  const rows = await db.query<{ sender: string; name: string }>(
    "select distinct sender, sender_name as name from public.messages where user_id = $1 and channel = 'email' and sender_name <> ''", [userId]);
  const names: BankNames = new Map();
  for (const { sender, name } of rows.sort((a, b) => a.name.length - b.name.length || a.name.localeCompare(b.name))) {
    if (!names.has(domainOf(sender))) names.set(domainOf(sender), name);
  }
  return names;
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
  if (!banks.size) return;
  const accounts = await tx.query<{ id: string; name: string; first_name: string | null; tails: string[] }>(
    'select id, name, first_name, tails from public.accounts where user_id = $1', [userId]);
  const taken = new Set(accounts.map((a) => a.name.toLowerCase()));
  for (const { id, name, first_name, tails } of accounts) {
    if (first_name) continue;
    for (const [domain, bank] of banks) {
      const made = nameFor(`@${domain}`, false);
      // The app adds "card", and the last digits or a number when two would be called the same.
      if (bank === made || !name.startsWith(made) || !/^(?: card)?(?: \d+)?$/.test(name.slice(made.length))) continue;
      let better = bank + name.slice(made.length);
      if (taken.has(better.toLowerCase()) && tails[0]) better += ` ${tails[0]}`;
      if (taken.has(better.toLowerCase())) break;
      taken.add(better.toLowerCase());
      await tx.query('update public.accounts set name = $3 where user_id = $1 and id = $2', [userId, id, better]);
      break;
    }
  }
}
