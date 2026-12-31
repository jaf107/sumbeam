import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { google } from '../server/google.ts';
import { handle, type Env } from '../server/routes.ts';
import { seal } from '../server/seal.ts';
import { ANN, BEN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';

// The device keeps the Google refresh token. The server keeps only its sha256, and swaps it only for the person it was given to.

let db: Db, fake: FakeGoogle, env: Env;

/** A guest's anonymous sign-in, as Supabase makes it. */
const GUEST = '00000000-0000-4000-8000-00000000cafe';

async function call(who: string | undefined, path: string, body?: object) {
  const header = who === GUEST ? 'x-guest' : 'x-user';
  const req = new Request(`https://x.example/gmail${path}`, { method: 'POST', headers: who ? { [header]: who } : {}, ...(body && { body: JSON.stringify(body) }) });
  const res = await handle(req, env);
  return { status: res.status, body: await res.json() as any };
}
const count = async (table: string) => Number((await db.query<{ n: number }>(`select count(*) n from ${table}`))[0]!.n);
const nothingKept = async () => {
  for (const table of ['vault.secrets', 'public.gmail_connections', 'public.gmail_states']) assert.equal(await count(table), 0, table);
  assert.equal(JSON.stringify(await db.query('select * from public.device_gmail_keys')).includes('refresh-1'), false);
};
/** Connects [who] for the device, as the app does. */
async function connect(who: string) {
  const state = new URL((await call(who, '/start')).body.url).searchParams.get('state');
  return await call(who, '/finish', { code: 'good-code', state, keep: 'device' });
}

beforeEach(async () => {
  ({ db } = await database());
  fake = new FakeGoogle();
  env = {
    db, seal: await seal(Buffer.alloc(32, 7).toString('base64')), appUrl: 'sumbeam://gmail', user: async (req) => req.headers.get('x-user') ?? undefined,
    guest: async (req) => req.headers.get('x-guest') ?? undefined,
    google: google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example/gmail/callback', fetch: fake.fetch }),
  };
});

test('connecting for the device hands the refresh token back and keeps only its hash', async () => {
  assert.deepEqual(await connect(ANN), { status: 200, body: { email: 'ann@example.com', refreshToken: 'refresh-1' } });
  assert.equal(await count('public.device_gmail_keys'), 1);
  await nothingKept();
});

test('a pass swaps the refresh token for an hour of access, and keeps and logs nothing', async () => {
  const logged: unknown[] = [];
  const [error, warn, log] = [console.error, console.warn, console.log];
  console.error = console.warn = console.log = (...line: unknown[]) => { logged.push(...line); };
  try {
    await connect(ANN);
    const { status, body } = await call(ANN, '/pass', { refreshToken: 'refresh-1' });
    assert.equal(status, 200);
    assert.equal(body.access, 'access');
    assert.ok(Math.abs(Date.parse(body.expiresAt) - Date.now() - 3599_000) < 5000);
    fake.withdrawn = true;
    assert.deepEqual(await call(ANN, '/pass', { refreshToken: 'refresh-1' }), { status: 409, body: { error: 'reconnect' } });
  } finally {
    [console.error, console.warn, console.log] = [error, warn, log];
  }
  assert.deepEqual(logged, []);
  await nothingKept();
});

test('a pass needs a signed-in person and a token', async () => {
  assert.equal((await call(undefined, '/pass', { refreshToken: 'refresh-1' })).status, 401);
  assert.equal((await call(ANN, '/pass', {})).status, 400);
});

test('a pass is only for a token given to this person', async () => {
  await connect(ANN);
  // Someone who took the token from Ann's device and signs in as Ben gets nothing, and Google is never asked.
  fake.withdrawn = true;
  assert.deepEqual(await call(BEN, '/pass', { refreshToken: 'refresh-1' }), { status: 409, body: { error: 'reconnect' } });
  assert.deepEqual(await call(ANN, '/pass', { refreshToken: 'made-up' }), { status: 409, body: { error: 'reconnect' } });
});

test('passes are limited to 20 an hour, and the count starts again after an hour', async () => {
  await connect(ANN);
  for (let i = 0; i < 20; i++) assert.equal((await call(ANN, '/pass', { refreshToken: 'refresh-1' })).status, 200);
  assert.deepEqual(await call(ANN, '/pass', { refreshToken: 'refresh-1' }), { status: 429, body: { error: 'try_again' } });
  await db.query("update public.device_gmail_keys set counted_from = now() - interval '61 minutes'");
  assert.equal((await call(ANN, '/pass', { refreshToken: 'refresh-1' })).status, 200);
});

test('a guest may connect Gmail for the device and swap the key, and nothing else', async () => {
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true)', [GUEST]);
  assert.equal((await connect(GUEST)).status, 200);
  assert.equal((await call(GUEST, '/pass', { refreshToken: 'refresh-1' })).status, 200);
  await nothingKept();
  for (const path of ['/sync', '/rebuild', '/download', '/disconnect', '/read-again']) assert.equal((await call(GUEST, path)).status, 401, path);
  // Our server never keeps a guest's token to read their email.
  const state = new URL((await call(GUEST, '/start')).body.url).searchParams.get('state');
  assert.equal((await call(GUEST, '/finish', { code: 'good-code', state })).status, 401);
});

test('a guest who adds an account brings their Gmail token, which then works only for that account', async () => {
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true)', [GUEST]);
  await connect(GUEST);
  assert.equal((await call(ANN, '/pass', { refreshToken: 'refresh-1' })).status, 200);
  assert.deepEqual(await call(GUEST, '/pass', { refreshToken: 'refresh-1' }), { status: 409, body: { error: 'reconnect' } });
  assert.deepEqual(await call(BEN, '/pass', { refreshToken: 'refresh-1' }), { status: 409, body: { error: 'reconnect' } });
});
