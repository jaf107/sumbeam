import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import { handleAccount } from '../server/account.ts';
import type { Db } from '../server/db.ts';
import { google } from '../server/google.ts';
import { ANN, BEN, database } from './database.ts';

const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
let db: Db;

/** `inUse` is the sign-in written in the key. */
async function call(action: string, user?: string, body?: unknown, inUse = id(11), amr: unknown = []) {
  const key = `a.${Buffer.from(JSON.stringify({ session_id: inUse, amr })).toString('base64url')}.b`;
  const headers = { authorization: `Bearer ${key}`, ...(user && { 'x-user': user }) };
  const req = new Request(`https://x.example/functions/v1/account/${action}`, { method: body ? 'POST' : 'GET', headers, body: body ? JSON.stringify(body) : undefined });
  const env = { db, google: google({ clientId: 'id', clientSecret: 's', redirectUri: 'https://x.example' }), user: async (r: Request) => r.headers.get('x-user') ?? undefined };
  const res = await handleAccount(req, env);
  return { status: res.status, body: await res.json() as any };
}
const left = async () => (await db.query<{ id: string }>('select id from auth.sessions order by id')).map((row) => row.id);

beforeEach(async () => {
  ({ db } = await database());
  await db.query(`insert into auth.sessions (id, user_id, user_agent, created_at, refreshed_at, not_after) values
    ('${id(11)}', '${ANN}', 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X)', '2026-12-01T00:00:00Z', '2026-12-10T08:00:00', null),
    ('${id(12)}', '${ANN}', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)', '2026-12-02T00:00:00Z', null, null),
    ('${id(13)}', '${ANN}', null, '2026-12-03T00:00:00Z', null, '2026-12-04T00:00:00Z'),
    ('${id(14)}', '${BEN}', null, '2026-12-05T00:00:00Z', null, null)`);
});

test('a person sees where they are signed in, and nobody else’s', async () => {
  assert.equal((await call('phones')).status, 401);
  assert.deepEqual((await call('phones', ANN)).body, [
    { id: id(11), name: 'iPhone', lastUsed: '2026-12-10T08:00:00.000Z', isThis: true },
    { id: id(12), name: 'Mac', lastUsed: '2026-12-02T00:00:00.000Z', isThis: false },
  ]);
  assert.deepEqual((await call('phones', BEN, undefined, id(14))).body.map((p: any) => [p.name, p.isThis]), [['Another device', true]]);
});

test('signing out a phone ends only that sign-in, and only the person’s own', async () => {
  assert.equal((await call('sign-out', undefined, { id: id(12) })).status, 401);
  await call('sign-out', ANN, { id: id(14) });
  assert.equal((await call('sign-out', ANN, { id: "x' or true" })).status, 400);
  assert.equal((await left()).length, 4);
  assert.equal((await call('sign-out', ANN, { id: id(12) })).status, 200);
  assert.deepEqual(await left(), [id(11), id(13), id(14)]);
});

test('deleting needs an email code from the last 5 minutes, not only a sign-in', async () => {
  const now = Math.floor(Date.now() / 1000);
  const people = async () => (await db.query<{ id: string }>('select id from auth.users order by id')).map((row) => row.id);
  const before = await people();
  for (const amr of [[], [{ method: 'oauth', timestamp: now }], [{ method: 'otp', timestamp: now - 6 * 60 }], 'otp', [{ method: 'otp', timestamp: `${now}` }]]) {
    const res = await call('delete', ANN, {}, id(11), amr);
    assert.deepEqual([res.status, res.body], [403, { error: 'fresh_code' }], JSON.stringify(amr));
  }
  assert.deepEqual(await people(), before);
  assert.equal((await call('delete', undefined, {}, id(11), [{ method: 'otp', timestamp: now }])).status, 401);
  assert.equal((await call('delete', ANN, {}, id(11), [{ method: 'password', timestamp: now - 9999 }, { method: 'otp', timestamp: now - 10 }])).status, 200);
  assert.deepEqual(await people(), before.filter((person) => person !== ANN));
});

test('the locked copy goes only with the proof from the data key, and only once the device has all of it', async () => {
  const proof = 'invented proof', [mine, other] = [id(21), id(22)];
  for (const who of [ANN, BEN]) {
    await db.query("insert into public.locked_keys (user_id, locked, key_check) values ($1, '{}', 'check')", [who]);
    await db.query("insert into public.locked_changes (user_id, device_id, box, key_check, made_at) values ($1, $2, 'x', 'check', '2027-01-01T08:00:00.000002Z')", [who, other]);
    await db.query("insert into public.device_handoffs (id, user_id, box) values (gen_random_uuid(), $1, 'x')", [who]);
  }
  const ask = async (given: unknown, seen: unknown = null) => {
    const { status, body } = await call('stop-sync', ANN, { proof: given, device: mine, seen });
    return [status, body.deleted ?? body.error];
  };
  assert.equal((await call('stop-sync', undefined, { proof })).status, 401);
  assert.deepEqual(await ask(proof), [403, 'wrong_key'], 'no check kept yet');
  await db.query("update public.locked_keys set delete_check = encode(sha256(convert_to($1, 'UTF8')), 'hex')", [proof]);
  assert.deepEqual(await ask('a guess'), [403, 'wrong_key']);
  assert.deepEqual(await ask(7), [400, 'bad_request']);
  assert.deepEqual(await ask(proof, 'soon'), [400, 'bad_request']);
  assert.deepEqual(await ask(proof), [200, false], 'never saw the other device');
  assert.deepEqual(await ask(proof, '2027-01-01T08:00:00.000001+00:00'), [200, false]);
  assert.deepEqual(await ask(proof, '2027-01-01T08:00:00.000002+00:00'), [200, true]);
  for (const table of ['locked_changes', 'locked_keys', 'device_handoffs']) {
    assert.deepEqual(await db.query(`select user_id from public.${table}`), [{ user_id: BEN }], table);
  }
});
