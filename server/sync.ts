import type { Db } from './db.ts';
import { GoogleLimit, ReconnectNeeded, type Google } from './google.ts';
import { rebuild } from './ledger.ts';
import { readEmail, readerVersion, type GmailMessage } from './reader.ts';
import type { Seal } from './seal.ts';

const FIRST_IMPORT_DAYS = 90;
const OVERLAP_SECONDS = 600; // mail can arrive a little late
const BATCH = 100;
const PARALLEL = 10;
const LEASE = '3 minutes';

export interface SyncResult {
  saved: number;
  /** True when older mail is still waiting for the next run. */
  more: boolean;
  /** How many emails were looked at, other than payments included. */
  read: number;
  /** True when Google wants a pause first. What was read until then is saved. */
  limited: boolean;
}

/** Fetches new money emails for one person, saves the real transactions and rebuilds the entries. */
export async function syncUser(db: Db, google: Google, seal: Seal, userId: string, now = new Date()): Promise<SyncResult | 'busy' | 'not_connected'> {
  const [connection] = await db.query<{ synced_to: Date | string | null; token_secret_id: string; entries_stale: boolean }>(
    `update public.gmail_connections set checked_at = now(), busy_until = now() + interval '${LEASE}'
     where user_id = $1 and (busy_until is null or busy_until < now()) returning synced_to, token_secret_id, entries_stale`, [userId]);
  if (!connection) {
    const [row] = await db.query('select 1 from public.gmail_connections where user_id = $1', [userId]);
    return row ? 'busy' : 'not_connected';
  }
  try {
    const [secret] = await db.query<{ decrypted_secret: string }>('select decrypted_secret from vault.decrypted_secrets where id = $1', [connection.token_secret_id]);
    if (!secret) throw new ReconnectNeeded('The saved Google access is missing.');
    const access = await google.refresh(secret.decrypted_secret);

    const from = connection.synced_to
      ? Math.floor(new Date(connection.synced_to).getTime() / 1000) - OVERLAP_SECONDS
      : Math.floor(now.getTime() / 1000) - FIRST_IMPORT_DAYS * 86_400;
    let limited = false;
    /** Undefined when Google wants a pause. */
    const unlessLimited = <T>(work: Promise<T>) => work.catch((error: unknown) => {
      if (!(error instanceof GoogleLimit)) throw error;
      console.warn(error.message);
      limited = true;
      return undefined;
    });

    const listed = (await unlessLimited(google.list(access, from)) ?? []).reverse(); // oldest first, so a stopped import resumes where it ended
    const known = new Set((await db.query<{ external_id: string }>(
      "select external_id from public.messages where user_id = $1 and channel = 'email' and external_id = any($2::text[])", [userId, listed])).map((r) => r.external_id));
    const waiting = listed.filter((id) => !known.has(id));
    const batch = waiting.slice(0, BATCH);

    let saved = 0;
    let read = 0;
    let newest = 0;
    for (let i = 0; i < batch.length; i += PARALLEL) {
      const mails = await unlessLimited(Promise.all(batch.slice(i, i + PARALLEL).map((id) => google.message(access, id))));
      if (!mails) break;
      read += mails.length;
      for (const mail of mails) {
        if (!mail) continue;
        newest = Math.max(newest, Number(mail.internalDate));
        const receivedAt = new Date(Number(mail.internalDate)).toISOString();
        const { sender, text, result } = readOne(mail, receivedAt);
        if (!text) continue;
        if (!saved) await db.query('update public.gmail_connections set entries_stale = true where user_id = $1', [userId]);
        await db.query(
          `with saved as (
             insert into public.messages (user_id, channel, sender, external_id, received_at, body)
             values ($1, 'email', $2, $3, $4, $5) on conflict do nothing returning id)
           insert into public.readings (message_id, user_id, result, reader_version) select id, $1, $6::text::jsonb, $7 from saved`,
          [userId, sender, mail.id, receivedAt, await seal.close(text, userId), JSON.stringify(result), readerVersion]);
        saved++;
      }
    }
    const more = limited || waiting.length > batch.length;
    if (saved || connection.entries_stale) await rebuild(db, seal, userId);
    // The next run starts a second before the end of this batch. Starting earlier could find the same unsaved mail for ever.
    const syncedTo = more ? new Date(Math.max(newest, from * 1000) + (OVERLAP_SECONDS - 1) * 1000) : now;
    await db.query('update public.gmail_connections set busy_until = null, entries_stale = false, synced_to = $2, last_error = null where user_id = $1', [userId, syncedTo.toISOString()]);
    return { saved, more, read, limited };
  } catch (error) {
    // Only a short reason is kept. Never the message or a token.
    const reason = error instanceof ReconnectNeeded ? 'reconnect' : 'failed';
    await db.query('update public.gmail_connections set busy_until = null, last_error = $2 where user_id = $1', [userId, reason]);
    throw error;
  }
}

/** One email the reader trips over must not keep every later one from arriving. */
function readOne(mail: GmailMessage, receivedAt: string): ReturnType<typeof readEmail> {
  try {
    return readEmail(mail, receivedAt);
  } catch {
    console.error('An email could not be read and was skipped.');
    return { sender: '' };
  }
}
