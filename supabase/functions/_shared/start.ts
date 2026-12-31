import postgres from 'npm:postgres@3.4.7';
import type { Db } from '../../../server/db.ts';

/** What every function needs from Supabase. */

export const need = (name: string): string => {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set.`);
  return value;
};

const sql = postgres(need('SUPABASE_DB_URL'), { max: 3, prepare: false });
const wrap = (client: postgres.Sql | postgres.TransactionSql): Db => ({
  query: async <T>(text: string, params: unknown[] = []) => [...await client.unsafe(text, params as never[])] as T[],
  transaction: async <T>(work: (db: Db) => Promise<T>) => await sql.begin((tx) => work(wrap(tx))) as T,
});
export const db = wrap(sql);

export const base = need('SUPABASE_URL');

/** Asks Supabase whose sign-in this is, so one that has ended or was made up is refused. */
async function who(req: Request): Promise<{ id: string; is_anonymous?: boolean } | undefined> {
  const authorization = req.headers.get('authorization');
  if (!authorization) return undefined;
  const res = await fetch(`${base}/auth/v1/user`, { headers: { authorization, apikey: need('SUPABASE_ANON_KEY') } });
  if (res.ok) return await res.json() as { id: string; is_anonymous?: boolean };
  // Only a clear no means signed out. When Supabase is busy, the app is told to try again.
  if (res.status === 401 || res.status === 403) return undefined;
  throw new Error('Supabase could not say who this is.');
}

/** The id of someone with an account. A guest's anonymous sign-in is refused, as if signed out. */
export const user = async (req: Request) => {
  const found = await who(req);
  return found && !found.is_anonymous ? found.id : undefined;
};

/** The id of a guest's anonymous sign-in, which may only swap a Google key (`server/routes.ts`). */
export const guest = async (req: Request) => {
  const found = await who(req);
  return found?.is_anonymous ? found.id : undefined;
};

/** Addresses of our own web app, with a comma between them. No other site may ask from a browser. */
export const origins = (Deno.env.get('APP_ORIGINS') ?? 'https://sumbeam.app').split(',').map((origin) => origin.trim());
