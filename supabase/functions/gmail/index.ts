import postgres from 'npm:postgres@3.4.7';
import type { Db } from '../../../server/db.ts';
import { google } from '../../../server/google.ts';
import { handle } from '../../../server/routes.ts';
import { seal } from '../../../server/seal.ts';

const need = (name: string): string => {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set.`);
  return value;
};

const sql = postgres(need('SUPABASE_DB_URL'), { max: 3, prepare: false });
const wrap = (client: postgres.Sql | postgres.TransactionSql): Db => ({
  query: async <T>(text: string, params: unknown[] = []) => [...await client.unsafe(text, params as never[])] as T[],
  transaction: async <T>(work: (db: Db) => Promise<T>) => await sql.begin((tx) => work(wrap(tx))) as T,
});

const base = need('SUPABASE_URL');
const messageSeal = await seal(need('MESSAGE_KEY'));

async function user(req: Request): Promise<string | undefined> {
  const authorization = req.headers.get('authorization');
  if (!authorization) return undefined;
  const res = await fetch(`${base}/auth/v1/user`, { headers: { authorization, apikey: need('SUPABASE_ANON_KEY') } });
  return res.ok ? (await res.json() as { id: string }).id : undefined;
}

Deno.serve((req) =>
  handle(req, {
    db: wrap(sql),
    google: google({ clientId: need('GOOGLE_CLIENT_ID'), clientSecret: need('GOOGLE_CLIENT_SECRET'), redirectUri: `${base}/functions/v1/gmail/callback` }),
    seal: messageSeal,
    user,
    appUrl: Deno.env.get('APP_GMAIL_URL') ?? 'sumbeam://gmail',
  })
);
