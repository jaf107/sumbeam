import type { Db } from './db.ts';
import type { Google } from './google.ts';
import { endGmail } from './routes.ts';
import { json } from './web.ts';

export interface AccountEnv {
  db: Db;
  google: Google;
  user(req: Request): Promise<string | undefined>;
}

/** `POST /delete` removes a person for good. Every table hangs on their row, so nothing of theirs stays behind. */
export async function handleAccount(req: Request, env: AccountEnv): Promise<Response> {
  try {
    if (req.method !== 'POST' || !new URL(req.url).pathname.endsWith('/delete')) return json({ error: 'not_found' }, 404);
    const userId = await env.user(req);
    if (!userId) return json({ error: 'sign_in' }, 401);
    await endGmail(env, userId);
    await env.db.query('delete from auth.users where id = $1', [userId]);
    return json({ ok: true });
  } catch (error) {
    console.error(error instanceof Error ? error.name : 'unknown error');
    return json({ error: 'try_again' }, 502);
  }
}
