import type { Db } from './db.ts';
import { GoogleLimit, ReconnectNeeded, type Google } from './google.ts';
import { hasOldReadings, rebuild } from './ledger.ts';
import { findSenderNames } from './names.ts';
import { readEmail, readerVersion, type GmailMessage } from './reader.ts';
import type { Seal } from './seal.ts';
import { keptPieces } from './why.ts';

const DAY = 86_400_000;
const KEEP_TEXT_DAYS = 90; // as in private.clean_up
const ASK_ABOUT_CASH_DAYS = 14; // nobody remembers what they paid in cash long ago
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

/** Opens the person's Gmail with the access they gave. */
export async function openGmail(db: Db, google: Google, userId: string): Promise<string> {
  const [secret] = await db.query<{ decrypted_secret: string }>(
    `select s.decrypted_secret from public.gmail_connections c join vault.decrypted_secrets s on s.id = c.token_secret_id where c.user_id = $1`, [userId]);
  if (!secret) throw new ReconnectNeeded('The saved Google access is missing.');
  return await google.refresh(secret.decrypted_secret);
}

/**
 * Fetches new money emails for one person, saves the real transactions and rebuilds the entries.
 * New mail comes first, from the oldest to the newest. Then, if the person went further back, older mail follows, from the
 * newest to the oldest. So what is read never has a gap, and a run that stops goes on where it ended.
 */
export async function syncUser(db: Db, google: Google, seal: Seal, userId: string, now = new Date()): Promise<SyncResult | 'busy' | 'not_connected'> {
  const [connection] = await db.query<{ synced_to: Date | string | null; read_from: Date | string; covered_from: Date | string | null; entries_stale: boolean }>(
    `update public.gmail_connections set checked_at = now(), busy_until = now() + interval '${LEASE}'
     where user_id = $1 and (busy_until is null or busy_until < now()) returning synced_to, read_from, covered_from, entries_stale`, [userId]);
  if (!connection) {
    const [row] = await db.query('select 1 from public.gmail_connections where user_id = $1', [userId]);
    return row ? 'busy' : 'not_connected';
  }
  try {
    const access = await openGmail(db, google, userId);
    const start = new Date(connection.read_from);
    const synced = connection.synced_to && new Date(connection.synced_to);
    // Also when the person moved the start past what the first import had reached.
    const isFirst = !synced || synced < start;
    const from = isFirst ? start : new Date(synced.getTime() - OVERLAP_SECONDS * 1000);
    let limited = false;
    /** Undefined when Google wants a pause. */
    const unlessLimited = <T>(work: Promise<T>) => work.catch((error: unknown) => {
      if (!(error instanceof GoogleLimit)) throw error;
      console.warn(error.message);
      limited = true;
      return undefined;
    });

    let saved = 0;
    let read = 0;
    /** Reads the ones that aren't saved yet, up to the limit of one run. Returns when the first and last of them came. */
    const readSome = async (ids: string[]) => {
      const known = new Set((await db.query<{ external_id: string }>(
        "select external_id from public.messages where user_id = $1 and channel in ('email', 'sms') and external_id = any($2::text[])", [userId, ids])).map((r) => r.external_id));
      const waiting = ids.filter((id) => !known.has(id));
      const batch = waiting.slice(0, BATCH - read);
      const times: number[] = [];
      let done = 0;
      for (let i = 0; i < batch.length; i += PARALLEL) {
        const mails = await unlessLimited(Promise.all(batch.slice(i, i + PARALLEL).map((id) => google.message(access, id))));
        if (!mails) break;
        done += mails.length;
        for (const mail of mails) {
          if (!mail) continue;
          times.push(Number(mail.internalDate));
          if (await save(mail)) saved++;
        }
      }
      read += done;
      return { left: waiting.length - done, oldest: Math.min(...times), newest: Math.max(0, ...times) };
    };
    const save = async (mail: GmailMessage) => {
      const sentAt = new Date(Number(mail.internalDate)).toISOString();
      const { channel = 'email', receivedAt = sentAt, sender, senderName, text, result } = readOne(mail, sentAt);
      if (!text) return false;
      const age = now.getTime() - Number(mail.internalDate);
      if (result?.reading?.isCash && age > ASK_ABOUT_CASH_DAYS * DAY) return false;
      if (!saved) await db.query('update public.gmail_connections set entries_stale = true where user_id = $1', [userId]);
      const isOld = age > KEEP_TEXT_DAYS * DAY;
      await db.query(
        `with saved as (
           insert into public.messages (user_id, channel, sender, external_id, received_at, body, sender_name)
           values ($1, $10, $2, $3, $4, $5, $9) on conflict do nothing returning id)
         insert into public.readings (message_id, user_id, result, reader_version, pieces) select id, $1, $6::text::jsonb, $7, $8 from saved`,
        [userId, sender, mail.id, receivedAt, isOld ? null : await seal.close(text, userId), JSON.stringify(result), readerVersion, await keptPieces(seal, userId, text, receivedAt), senderName, channel]);
      return true;
    };

    const newMail = await readSome((await unlessLimited(google.list(access, from)) ?? []).reverse());
    const moreNew = limited || newMail.left > 0;
    // The next run starts a second before the end of this batch. Starting earlier could find the same unsaved mail for ever.
    const syncedTo = moreNew ? new Date(Math.max(newMail.newest, from.getTime()) + (OVERLAP_SECONDS - 1) * 1000) : now;

    let covered = isFirst || !connection.covered_from ? start : new Date(connection.covered_from);
    let olderLeft: number | null = null;
    if (!moreNew && start < covered && read < BATCH) {
      const listed = await unlessLimited(google.list(access, start, covered));
      if (listed) {
        const older = await readSome(listed);
        olderLeft = older.left;
        if (!older.left) covered = start;
        else if (older.oldest < covered.getTime()) covered = new Date(older.oldest);
      }
    }

    const newNames = !limited && await unlessLimited(findSenderNames(db, google, access, userId));
    // Messages read with older rules follow in the next runs, a few in each.
    if (saved || newNames || connection.entries_stale || await hasOldReadings(db, userId)) await rebuild(db, seal, userId);
    const moreToRead = moreNew || await hasOldReadings(db, userId);
    // The person may have chosen another start meanwhile. Then there is more to do, and the count is about that one.
    const [after] = await db.query<{ unfinished: boolean }>(
      `update public.gmail_connections set busy_until = null, entries_stale = false, last_error = null, synced_to = $2, covered_from = $3,
         unfinished = $4 or read_from < $3, older_left = case when read_from = $5 then coalesce($6, older_left) else older_left end
       where user_id = $1 returning unfinished`,
      [userId, syncedTo.toISOString(), covered.toISOString(), moreToRead, start.toISOString(), olderLeft]);
    return { saved, more: after?.unfinished ?? false, read, limited };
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
    return { sender: '', senderName: '' };
  }
}
