import type { Db } from './db.ts';
import type { Google } from './google.ts';
import { endGmail } from './routes.ts';
import { json } from './web.ts';

export interface AccountEnv {
  db: Db;
  google: Google;
  user(req: Request): Promise<string | undefined>;
}

/** What a person can do with their account as a whole: see where it is signed in, end a sign-in, or delete it all. */
export async function handleAccount(req: Request, env: AccountEnv): Promise<Response> {
  try {
    const action = `${req.method} /${new URL(req.url).pathname.split('/').pop()}`;
    if (!['GET /phones', 'POST /sign-out', 'POST /delete'].includes(action)) return json({ error: 'not_found' }, 404);
    const userId = await env.user(req);
    if (!userId) return json({ error: 'sign_in' }, 401);
    if (action === 'GET /phones') return json(await phones(env.db, userId, thisSignIn(req)));
    if (action === 'POST /sign-out') return await signOutPhone(req, env.db, userId);
    // A stolen sign-in mustn't be enough: the person typed a code from their email just now (`codeIsFresh`).
    if (!codeIsFresh(req)) return json({ error: 'fresh_code' }, 403);
    // Every table hangs on the person's row, so nothing of theirs stays behind.
    await endGmail(env, userId);
    await env.db.query('delete from auth.users where id = $1', [userId]);
    return json({ ok: true });
  } catch (error) {
    console.error(error instanceof Error ? error.name : 'unknown error');
    return json({ error: 'try_again' }, 502);
  }
}

async function phones(db: Db, userId: string, current: string | undefined) {
  const rows = await db.query<{ id: string; user_agent: string | null; last_used: Date }>(
    `select id, user_agent, coalesce(refreshed_at at time zone 'utc', created_at) as last_used from auth.sessions
     where user_id = $1 and (not_after is null or not_after > now()) order by last_used desc`, [userId]);
  return rows.map((row) => ({ id: row.id, name: phoneName(row.user_agent ?? ''), lastUsed: row.last_used, isThis: row.id === current }));
}

/** Without its sign-in, that phone can't get a new short key, and the one it has ends within an hour. */
async function signOutPhone(req: Request, db: Db, userId: string): Promise<Response> {
  const { id } = await req.json().catch(() => ({})) as { id?: unknown };
  if (typeof id !== 'string' || !/^[0-9a-f-]{36}$/.test(id)) return json({ error: 'bad_request' }, 400);
  await db.query('delete from auth.sessions where id = $1 and user_id = $2', [id, userId]);
  return json({ ok: true });
}

/** Which sign-in is asking. Supabase wrote this in the key, and `env.user` has already checked that the key is real. */
function thisSignIn(req: Request): string | undefined {
  return keyPart(req)?.session_id;
}

/** What Supabase wrote in the key. Only read after `env.user` has checked the key. */
function keyPart(req: Request): any {
  try {
    const middle = req.headers.get('authorization')!.split('.')[1]!;
    return JSON.parse(atob(middle.replaceAll('-', '+').replaceAll('_', '/')));
  } catch {
    return undefined;
  }
}

/** How long after an email code the account may be deleted. The app deletes right after checking the code. */
const freshFor = 5 * 60;

/**
 * Whether this sign-in began with an email code or link in the last [freshFor] seconds. Supabase writes how and when in
 * the key's `amr`, and keeps that time when the key is renewed, so a stolen sign-in can't make it new without the inbox.
 */
function codeIsFresh(req: Request, now = Date.now() / 1000): boolean {
  const ways = keyPart(req)?.amr;
  if (!Array.isArray(ways)) return false;
  return ways.some((way) => ['otp', 'magiclink'].includes(way?.method) && typeof way.timestamp === 'number' && now - way.timestamp < freshFor);
}

/** Browsers send a long line about themselves. The iPhone's also mentions Mac, so it goes first. */
function phoneName(browser: string): string {
  const names: [RegExp, string][] = [
    [/iPhone/, 'iPhone'], [/iPad/, 'iPad'], [/Android/, 'Android phone'], [/Macintosh/, 'Mac'], [/Windows/, 'Windows computer'], [/CrOS|Linux/, 'Computer'],
  ];
  return names.find(([word]) => word.test(browser))?.[1] ?? 'Another device';
}
