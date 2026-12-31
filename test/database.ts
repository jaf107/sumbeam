import { readdirSync, readFileSync } from 'node:fs';
import { after } from 'node:test';
import { PGlite, type Transaction } from '@electric-sql/pglite';
import type { Db } from '../server/db.ts';

export const ANN = '00000000-0000-4000-8000-00000000000a';
export const BEN = '00000000-0000-4000-8000-00000000000b';

const wrap = (pg: PGlite | Transaction): Db => ({
  query: async <T>(sql: string, params: unknown[] = []) => (await pg.query(sql, params)).rows as T[],
  transaction: async <T>(work: (db: Db) => Promise<T>) => await (pg as PGlite).transaction((tx) => work(wrap(tx))) as T,
});

let template: Promise<File | Blob> | undefined;
const opened: PGlite[] = [];
after(async () => { for (const pg of opened) await pg.close(); }); // an open copy would keep the test run from ending

/** A fresh database with every migration and two people in it. It is built once and copied for each test. */
export async function database(): Promise<{ db: Db; pg: PGlite }> {
  const pg = new PGlite({ loadDataDir: await (template ??= build()) });
  opened.push(pg);
  return { db: wrap(pg), pg };
}

async function build(): Promise<File | Blob> {
  const pg = new PGlite();
  // Stand-ins for the parts Supabase provides. Like Supabase, it opens every new table to the app unless told otherwise.
  await pg.exec(`
    create role anon; create role authenticated; create role service_role;
    alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
    create schema auth; create table auth.users (id uuid primary key, is_anonymous boolean not null default false);
    create table auth.sessions (id uuid primary key, user_id uuid not null references auth.users (id) on delete cascade, user_agent text,
      created_at timestamptz default now(), refreshed_at timestamp, not_after timestamptz);
    create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
    grant usage on schema auth to anon, authenticated, service_role;
    create schema vault; create table vault.secrets (id uuid primary key default gen_random_uuid(), name text, secret text);
    create view vault.decrypted_secrets as select id, name, secret as decrypted_secret from vault.secrets;
    create function vault.create_secret(s text, n text default null) returns uuid language sql as 'insert into vault.secrets (secret, name) values (s, n) returning id';
    insert into auth.users values ('${ANN}'), ('${BEN}');`);
  const folder = new URL('../supabase/migrations/', import.meta.url);
  for (const file of readdirSync(folder).sort()) {
    const sql = readFileSync(new URL(file, folder), 'utf8');
    if (!sql.includes('cron.schedule')) await pg.exec(sql); // schedules need Supabase itself
  }
  const copy = await pg.dumpDataDir('none');
  await pg.close();
  return copy;
}
