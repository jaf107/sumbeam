import { hasMoved, type Db } from './db.ts';
import { rebuild } from './ledger.ts';
import { readerVersion, readSms } from './reader.ts';
import { toHex, type Seal } from './seal.ts';
import { json } from './web.ts';
import { keptPieces } from './why.ts';

export interface SmsEnv {
  db: Db;
  seal: Seal;
  /** Returns the signed-in person's id, or undefined. */
  user(req: Request): Promise<string | undefined>;
}

const LONGEST = 4000; // a real alert is far shorter, even in Bangla
const PER_DAY = 300;

/**
 * Two ways in. The iPhone Shortcut sends each SMS to `/add` with a key that can do nothing else. The signed-in app makes
 * that key at `/key`, ends it at `/stop`, and sends an SMS the person pasted to `/paste`.
 */
export async function handleSms(req: Request, env: SmsEnv): Promise<Response> {
  try {
    return await route(req, env);
  } catch (error) {
    // The error can quote the message, so only its kind is logged.
    console.error(error instanceof Error ? error.name : 'unknown error');
    return json({ error: 'try_again' }, 502);
  }
}

async function route(req: Request, env: SmsEnv): Promise<Response> {
  const path = `${req.method} ${new URL(req.url).pathname.replace(/^.*\/sms(?=\/|$)/, '')}`;
  if (path === 'POST /add') return await add(req, env);

  const userId = await env.user(req);
  if (!userId) return json({ error: 'sign_in' }, 401);
  // A person whose data moved gets SMS through Gmail on the device (P22). Only "stop" still works.
  if (path !== 'POST /stop' && await hasMoved(env.db, userId)) return json({ error: 'moved' }, 410);
  if (path === 'POST /key') return json({ key: await newKey(env.db, userId) });
  if (path === 'POST /stop') {
    // Switching SMS off has to work even if the Shortcut stays on the phone.
    await env.db.query('delete from public.sms_keys where user_id = $1', [userId]);
    return json({ ok: true });
  }
  if (path === 'POST /paste') return await paste(req, env, userId);
  return json({ error: 'not_found' }, 404);
}

async function newKey(db: Db, userId: string): Promise<string> {
  const random = crypto.getRandomValues(new Uint8Array(32));
  const key = `sumbeam_${toHex(random.buffer)}`;
  await db.query(
    `insert into public.sms_keys (user_id, fingerprint) values ($1, $2)
     on conflict (user_id) do update set fingerprint = excluded.fingerprint, made_at = now()`, [userId, await fingerprint(key)]);
  return key;
}

/** The key is random and long, so a plain fingerprint can't be guessed back. */
const fingerprint = async (key: string) => toHex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(key)));

async function add(req: Request, env: SmsEnv): Promise<Response> {
  const key = /^Bearer (sumbeam_[0-9a-f]{64})$/.exec(req.headers.get('authorization') ?? '')?.[1];
  if (!key) return json({ error: 'wrong_key' }, 401);
  const [owner] = await env.db.query<{ user_id: string; count: number }>(
    `update public.sms_keys set count = case when counted_on = current_date then count + 1 else 1 end, counted_on = current_date
     where fingerprint = $1 returning user_id, count`, [await fingerprint(key)]);
  if (!owner) return json({ error: 'wrong_key' }, 401);
  if (owner.count > PER_DAY) return json({ error: 'too_many' }, 429);

  const sms = await smsIn(req);
  if (!sms) return json({ error: 'bad_request' }, 400);
  // Two equal messages may be two real payments, so both are kept and the matcher asks.
  await save(env, owner.user_id, sms, crypto.randomUUID());
  // Always the same answer, so the key tells nothing about the account or how messages are read.
  return json({ ok: true });
}

async function paste(req: Request, env: SmsEnv, userId: string): Promise<Response> {
  const sms = await smsIn(req);
  if (!sms) return json({ error: 'bad_request' }, 400);
  const mark = await env.seal.mark(sms.text, userId);
  // Pasting is by hand, so the same text again is the same message.
  const [known] = await env.db.query<{ id: string }>(
    "select id from public.messages where user_id = $1 and channel = 'sms' and external_id like $2 limit 1", [userId, `${mark}:%`]);
  const id = known?.id ?? await save(env, userId, sms, 'pasted');
  return json({ message: id ?? null });
}

async function smsIn(req: Request): Promise<{ text: string; sender: string } | undefined> {
  if (Number(req.headers.get('content-length') ?? 0) > LONGEST * 8) return undefined;
  const body = await req.json().catch(() => undefined) as { text?: unknown; sender?: unknown } | undefined;
  if (typeof body?.text !== 'string' || !body.text.trim() || body.text.length > LONGEST) return undefined;
  const sender = typeof body.sender === 'string' ? body.sender.slice(0, 40) : '';
  // Banks send under a name. A plain number may be a friend's, and it isn't needed.
  return { text: body.text, sender: /\p{L}/u.test(sender) ? sender.trim() : '' };
}

/** Saves an SMS that is about a payment. Anything else, a login code above all, is forgotten here. */
async function save(env: SmsEnv, userId: string, sms: { text: string; sender: string }, copy: string): Promise<string | undefined> {
  const now = new Date().toISOString();
  const { text, result } = readSms(sms.text, now);
  if (!text) return undefined;
  const [saved] = await env.db.query<{ id: string }>(
    `with saved as (
       insert into public.messages (user_id, channel, sender, external_id, received_at, body)
       values ($1, 'sms', $2, $3, $4, $5) on conflict do nothing returning id)
     insert into public.readings (message_id, user_id, result, reader_version, pieces) select id, $1, $6::text::jsonb, $7, $8 from saved
     returning message_id as id`,
    [userId, sms.sender, `${await env.seal.mark(sms.text, userId)}:${copy}`, now, await env.seal.close(text, userId), JSON.stringify(result), readerVersion,
      await keptPieces(env.seal, userId, text, now)]);
  if (saved) await rebuild(env.db, env.seal, userId);
  return saved?.id;
}
