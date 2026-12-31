import { hasMoved, type Db } from './db.ts';
import { download } from './download.ts';
import { GoogleProblem, ReconnectNeeded, SCOPE, type Google } from './google.ts';
import { rebuild } from './ledger.ts';
import { toHex, type Seal } from './seal.ts';
import { chooseStart, countOlder, readAgain, readStart, startStatus } from './start_day.ts';
import { syncUser } from './sync.ts';
import { json } from './web.ts';
import { whyMessage } from './why.ts';

export interface Env {
  db: Db;
  google: Google;
  seal: Seal;
  /** Returns the signed-in person's id, or undefined. A guest's anonymous sign-in is undefined here. */
  user(req: Request): Promise<string | undefined>;
  /** Returns the id of a guest's anonymous sign-in, or undefined. */
  guest?(req: Request): Promise<string | undefined>;
  /** Where Google's answer is handed back to the app. */
  appUrl: string;
}

/**
 * start -> Google -> callback -> app -> finish.
 * The app finishes the connection while signed in, so a link sent by someone else can't attach your Gmail to their account.
 */
/** All a guest's anonymous sign-in may do. */
const GUEST_PATHS = new Set(['POST /start', 'POST /finish', 'POST /pass']);
/** All a person whose data moved to their devices may do: the devices read Gmail themselves, and borrow only our key swap. */
const MOVED_PATHS = new Set([...GUEST_PATHS, 'GET /status', 'POST /disconnect']);

export const handle = (req: Request, env: Env): Promise<Response> => guarded(() => route(req, env));

async function route(req: Request, env: Env): Promise<Response> {
  const path = `${req.method} ${new URL(req.url).pathname.replace(/^.*\/gmail(?=\/|$)/, '') || '/'}`;

  if (path === 'GET /callback') return callback(new URL(req.url), env.appUrl);
  if (path === 'POST /cron') return await cron(req, env);

  const person = await env.user(req);
  // A guest keeps everything on the device. Their anonymous sign-in only lets our server swap their Google key.
  const guestId = person || !GUEST_PATHS.has(path) ? undefined : await env.guest?.(req);
  const userId = person ?? guestId;
  if (!userId) return json({ error: 'sign_in' }, 401);
  const moved = person !== undefined && await hasMoved(env.db, person);
  if (moved && !MOVED_PATHS.has(path)) return json({ error: 'moved' }, 410);

  switch (path) {
    case 'POST /start': {
      const asked = await req.json().catch(() => ({})) as { choice?: unknown; day?: unknown; back?: unknown };
      const start = readStart(asked);
      // The state tells the callback where to hand the answer back: the iPhone or Mac app, or the web app.
      const state = (asked.back === 'app' ? APP_STATE : '') + crypto.randomUUID() + crypto.randomUUID();
      await env.db.query("delete from public.gmail_states where expires_at < now()");
      await env.db.query("insert into public.gmail_states (state, user_id, expires_at, start_choice, read_from) values ($1, $2, now() + interval '10 minutes', $3, $4)",
        [state, userId, start?.choice ?? null, start?.from.toISOString() ?? null]);
      return json({ url: env.google.consentUrl(state) });
    }
    case 'GET /status': {
      const [row] = await env.db.query('select email, synced_to, last_error from public.gmail_connections where user_id = $1', [userId]);
      return json({ connection: row ?? null });
    }
    case 'GET /start-day':
      return json({ start: await startStatus(env.db, userId) });
    case 'GET /older': { // how many emails a start day would add, before the person decides
      const start = readStart(Object.fromEntries(new URL(req.url).searchParams));
      if (!start) return json({ error: 'bad_request' }, 400);
      const count = await countOlder(env.db, env.google, userId, start.from);
      return count === undefined ? json({ error: 'not_connected' }, 404) : json({ count });
    }
    case 'POST /start-day': {
      const start = readStart(await req.json().catch(() => ({})) as { choice?: unknown; day?: unknown });
      if (!start) return json({ error: 'bad_request' }, 400);
      if (!await chooseStart(env.db, env.google, userId, start)) return json({ error: 'not_connected' }, 404);
      return json({ start: await startStatus(env.db, userId) });
    }
    case 'POST /read-again': { // emails from this day on, for ones that were missed
      const start = readStart({ ...await req.json().catch(() => ({})) as object, choice: 'day' });
      if (!start) return json({ error: 'bad_request' }, 400);
      const result = await readAgain(env.db, userId, start.from);
      if (result !== 'reading') return json({ error: result }, result === 'busy' ? 409 : 404);
      return json({ start: await startStatus(env.db, userId) });
    }
    case 'POST /finish':
      return await finish(req, env, userId, guestId !== undefined ? 'sign_in' : moved ? 'moved' : undefined);
    case 'POST /pass': { // the device keeps the refresh token, and only borrows our client secret to swap it
      const { refreshToken } = await req.json().catch(() => ({})) as { refreshToken?: unknown };
      if (typeof refreshToken !== 'string' || !refreshToken) return json({ error: 'bad_request' }, 400);
      // Only a token that /finish gave this person, so a token taken from a device can't be used from another account.
      // A guest who adds an account brings their token along: one a guest's anonymous sign-in got moves to the account.
      const [key] = await env.db.query<{ passes: number }>(
        `update public.device_gmail_keys set user_id = $1,
           passes = case when counted_from < now() - interval '1 hour' then 1 else passes + 1 end,
           counted_from = case when counted_from < now() - interval '1 hour' then now() else counted_from end
         where token_hash = $2 and (user_id = $1 or ($3 and user_id in (select id from auth.users where is_anonymous)))
         returning passes`, [userId, await sha256(refreshToken), guestId === undefined]);
      if (!key) return json({ error: 'reconnect' }, 409);
      if (key.passes > PASSES_AN_HOUR) return json({ error: 'try_again' }, 429);
      return json(await env.google.pass(refreshToken));
    }
    case 'POST /sync':
      return json({ result: await syncUser(env.db, env.google, env.seal, userId) });
    case 'POST /rebuild': // after an account is added or changed
      return json(await rebuild(env.db, env.seal, userId));
    case 'GET /message': { // why an entry or account is there
      const why = await whyMessage(env.db, env.seal, env.google, userId, new URL(req.url).searchParams.get('id'));
      return why ? json(why) : json({ error: 'not_found' }, 404);
    }
    case 'GET /download': // the one-time move of the person's data to their device
      return json(await download(env.db, env.seal, userId));
    case 'POST /disconnect':
      await endGmail(env, userId);
      return json({ ok: true });
  }
  return json({ error: 'not_found' }, 404);
}

/** A device asks about once an hour, when its pass ends. */
const PASSES_AN_HOUR = 20;

const sha256 = async (text: string) => toHex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)));

/** The iPhone and Mac apps open Google's page in Apple's sign-in window, which closes when it reaches this address. */
const APP_URL = 'app.sumbeam://gmail';
const APP_STATE = 'app-';

function callback(url: URL, appUrl: string): Response {
  const target = new URL(url.searchParams.get('state')?.startsWith(APP_STATE) ? APP_URL : appUrl);
  for (const name of ['code', 'state', 'error']) {
    const value = url.searchParams.get(name);
    if (value) target.searchParams.set(name, value);
  }
  return new Response(null, { status: 302, headers: { location: target.href } });
}

/** [onlyDevice] is why the token may only go back to the device: a guest, or a person who moved. */
async function finish(req: Request, env: Env, userId: string, onlyDevice?: 'sign_in' | 'moved'): Promise<Response> {
  const { code, state, keep } = await req.json().catch(() => ({})) as { code?: unknown; state?: unknown; keep?: unknown };
  if (typeof code !== 'string' || typeof state !== 'string') return json({ error: 'bad_request' }, 400);
  // Our server never reads a guest's email, or a moved person's: their token goes back to the device.
  if (onlyDevice && keep !== 'device') return json({ error: onlyDevice }, onlyDevice === 'moved' ? 410 : 401);
  const [valid] = await env.db.query<{ start_choice: string | null; read_from: Date | string | null }>('delete from public.gmail_states where state = $1 and user_id = $2 and expires_at > now() returning start_choice, read_from', [state, userId]);
  if (!valid) return json({ error: 'expired' }, 400);

  const tokens = await env.google.exchangeCode(code);
  if (!tokens.scope?.split(' ').includes(SCOPE) || !tokens.refresh_token) return json({ error: 'permission_missing' }, 400);
  const email = await env.google.email(tokens.access_token);
  // The device reads Gmail itself, so the token goes back to it and nothing is kept here.
  // Only its sha256 is kept, so /pass can tell it was given to this person.
  if (keep === 'device') {
    await env.db.query('insert into public.device_gmail_keys (user_id, token_hash) values ($1, $2) on conflict do nothing',
      [userId, await sha256(tokens.refresh_token)]);
    return json({ email, refreshToken: tokens.refresh_token });
  }
  await env.db.transaction(async (tx) => {
    const [secret] = await tx.query<{ id: string }>('select vault.create_secret($1) as id', [tokens.refresh_token]);
    await tx.query(
      `insert into public.gmail_connections as c (user_id, email, token_secret_id, start_choice, read_from)
       values ($1, $2, $3, coalesce($4, 'quarter'), $5)
       on conflict (user_id) do update set token_secret_id = excluded.token_secret_id, last_error = null, busy_until = null, unfinished = true,
         synced_to = case when c.email = excluded.email then c.synced_to end, covered_from = case when c.email = excluded.email then c.covered_from end,
         email = excluded.email`,
      [userId, email, secret!.id, valid.start_choice, new Date(valid.read_from ?? readStart({ choice: 'quarter' })!.from).toISOString()]);
  });
  return json({ email });
}

/** Gives Google's access back and forgets it. */
export async function endGmail(env: Pick<Env, 'db' | 'google'>, userId: string): Promise<void> {
  const [row] = await env.db.query<{ token: string | null }>(
    `select s.decrypted_secret as token from public.gmail_connections c
     left join vault.decrypted_secrets s on s.id = c.token_secret_id where c.user_id = $1`, [userId]);
  if (!row) return;
  if (row.token) await env.google.revoke(row.token).catch(() => undefined); // our copy is deleted either way
  await env.db.query('delete from public.gmail_connections where user_id = $1', [userId]);
}

/** Every three hours, and every minute while mail is still waiting, unless the app is reading it right now. The schedule in the database has the same rule. */
const isDue = `last_error is distinct from 'reconnect' and (unfinished and checked_at < now() - interval '50 seconds' or checked_at is null or checked_at < now() - interval '3 hours')
  and (busy_until is null or busy_until < now())`;

/** Called by the database when someone is due, with a secret only the two of them know. */
async function cron(req: Request, env: Env): Promise<Response> {
  const [ok] = await env.db.query(
    "select 1 as ok from vault.decrypted_secrets where name = 'gmail_cron' and decrypted_secret = $1", [req.headers.get('x-cron-secret') ?? '']);
  if (!ok) return json({ error: 'forbidden' }, 403);
  const due = await env.db.query<{ user_id: string }>(
    `select user_id from public.gmail_connections where ${isDue} order by checked_at nulls first limit 5`);
  let failed = 0;
  for (const { user_id } of due) await syncUser(env.db, env.google, env.seal, user_id).catch(() => failed++);
  return json({ checked: due.length, failed });
}

async function guarded(work: () => Promise<Response>): Promise<Response> {
  try {
    return await work();
  } catch (error) {
    if (error instanceof ReconnectNeeded) return json({ error: 'reconnect' }, 409);
    // Other errors can quote what was being read or saved, so only their kind is logged.
    console.error(error instanceof GoogleProblem ? error.message : error instanceof Error ? error.name : 'unknown error');
    return json({ error: 'try_again' }, 502);
  }
}
