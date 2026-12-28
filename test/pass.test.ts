import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { google } from '../server/google.ts';
import { handle, type Env } from '../server/routes.ts';
import { seal } from '../server/seal.ts';
import { ANN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';

// The device keeps the Google refresh token. The server only swaps it for an access token and keeps nothing.

let db: Db, fake: FakeGoogle, env: Env;

async function call(who: string | undefined, path: string, body?: object) {
  const req = new Request(`https://x.example/gmail${path}`, { method: 'POST', headers: who ? { 'x-user': who } : {}, ...(body && { body: JSON.stringify(body) }) });
  const res = await handle(req, env);
  return { status: res.status, body: await res.json() as any };
}
const count = async (table: string) => Number((await db.query<{ n: number }>(`select count(*) n from ${table}`))[0]!.n);
const nothingKept = async () => {
  for (const table of ['vault.secrets', 'public.gmail_connections', 'public.gmail_states']) assert.equal(await count(table), 0, table);
};

beforeEach(async () => {
  ({ db } = await database());
  fake = new FakeGoogle();
  env = {
    db, seal: await seal(Buffer.alloc(32, 7).toString('base64')), appUrl: 'sumbeam://gmail', user: async (req) => req.headers.get('x-user') ?? undefined,
    google: google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example/gmail/callback', fetch: fake.fetch }),
  };
});

test('connecting for the device hands the refresh token back and keeps nothing', async () => {
  const state = new URL((await call(ANN, '/start')).body.url).searchParams.get('state');
  assert.deepEqual(await call(ANN, '/finish', { code: 'good-code', state, keep: 'device' }), { status: 200, body: { email: 'ann@example.com', refreshToken: 'refresh-1' } });
  await nothingKept();
});

test('a pass swaps the refresh token for an hour of access, and keeps and logs nothing', async () => {
  const logged: unknown[] = [];
  const [error, warn, log] = [console.error, console.warn, console.log];
  console.error = console.warn = console.log = (...line: unknown[]) => { logged.push(...line); };
  try {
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
