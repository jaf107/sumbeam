import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { google } from '../server/google.ts';
import { handle, type Env } from '../server/routes.ts';
import { seal } from '../server/seal.ts';
import { readStart } from '../server/start_day.ts';
import { ANN, BEN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';
import { cardPurchase, message } from './samples.ts';

let db: Db, fake: FakeGoogle, env: Env;

async function call(method: string, path: string, body?: object, headers: Record<string, string> = {}, who = ANN) {
  const res = await handle(new Request(`https://x.example/gmail${path}`, { method, headers: { 'x-user': who, ...headers }, ...(body && { body: JSON.stringify(body) }) }), env);
  return { status: res.status, body: await res.json() as any };
}
async function connect(start?: object) {
  const { body } = await call('POST', '/start', start);
  fake.codes.add('good-code');
  return await call('POST', '/finish', { code: 'good-code', state: new URL(body.url).searchParams.get('state')! });
}
const sync = async () => (await call('POST', '/sync')).body.result;
/** Runs until nothing is left, and says how much each run saved. */
async function syncAll() {
  const runs: number[] = [];
  for (let more = true; more;) {
    const result = await sync();
    runs.push(result.saved);
    more = result.more;
    assert.ok(runs.length < 30, 'it never ends');
  }
  return runs;
}
const count = async (table: string) => Number((await db.query<{ n: number }>(`select count(*) n from ${table}`))[0]!.n);
const recent = (days: number) => new Date(Date.now() - days * 86_400_000).toISOString();
const purchase = (days: number) => cardPurchase(recent(days), `SHOP ${days}`, `${100 + days}.00`, recent(days).slice(0, 10), `${50_000 + days * 10}.00`);
const older = async () => (await call('GET', '/start-day')).body.start.older;

beforeEach(async () => {
  ({ db } = await database());
  fake = new FakeGoogle();
  env = {
    db, seal: await seal(Buffer.alloc(32, 7).toString('base64')), appUrl: 'sumbeam://gmail', user: async (req) => req.headers.get('x-user') ?? undefined,
    google: google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example/gmail/callback', fetch: fake.fetch }),
  };
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card A', 'card', '{3333}')`);
});

test('a start day is midnight in Dhaka, up to three years back', () => {
  const now = new Date('2026-12-24T19:00:00Z'); // already the 25th in Dhaka
  const from = (asked: object) => readStart(asked, now)?.from.toISOString();
  assert.equal(from({ choice: 'month' }), '2026-11-30T18:00:00.000Z');
  assert.equal(from({ choice: 'quarter' }), '2026-09-25T18:00:00.000Z');
  assert.equal(from({ choice: 'year' }), '2025-12-24T18:00:00.000Z');
  assert.equal(from({ choice: 'day', day: '2023-12-25' }), '2023-12-24T18:00:00.000Z');
  for (const day of ['2023-12-24', '2026-12-26', 'soon', undefined]) assert.equal(from({ choice: 'day', day }), undefined);
  assert.equal(from({}), undefined);
});

test('without a choice it is 90 days, and a choice from the setup is used for the first reading', async () => {
  fake.mails = [purchase(3), purchase(80), purchase(200)];
  await connect();
  assert.equal((await call('GET', '/start-day')).body.start.choice, 'quarter');
  await syncAll();
  assert.equal(await count('public.entries'), 2);

  await call('POST', '/disconnect');
  await connect({ choice: 'year' });
  await syncAll();
  assert.equal(await count('public.entries'), 3);
  assert.equal(await older(), null);
});

test('going further back counts first, reads only what is new, and adds nothing twice', async () => {
  const mails = [3, 40, 85, 95, 120, 200, 300, 400].map(purchase);
  mails.push(message('shop@shop.example', recent(150), 'Total paid: Tk 450. Your payment was received.'));
  fake.mails = mails;
  await connect();
  await syncAll();
  const before = await db.query<{ id: string }>('select id from public.entries order by id');
  assert.equal(before.length, 3);
  fake.fetched = [];

  assert.deepEqual((await call('GET', '/older?choice=year')).body, { count: 5 });
  assert.deepEqual((await call('POST', '/start-day', { choice: 'year' })).body.start.older, { total: 5, left: 5, added: 0, waiting: 0 });
  await syncAll();
  assert.equal(await count('public.entries'), 7);
  assert.equal(await count('public.messages'), 7);
  assert.deepEqual(await older(), { total: 5, left: 0, added: 4, waiting: 0 });
  assert.equal(fake.fetched.length, 5);
  const ids = new Set((await db.query<{ id: string }>('select id from public.entries')).map((e) => e.id));
  assert.ok(before.every(({ id }) => ids.has(id)));

  // Asking again changes nothing, because all of it is read.
  assert.deepEqual((await call('GET', '/older?choice=year')).body, { count: 0 });
  await syncAll();
  assert.equal(await count('public.entries'), 7);
});

test('the text of an email older than 90 days is never saved', async () => {
  fake.mails = [purchase(3), purchase(120)];
  await connect({ choice: 'year' });
  await syncAll();
  assert.deepEqual((await db.query<any>('select body is null as empty from public.messages order by received_at')).map((m) => m.empty), [true, false]);
  await call('POST', '/rebuild');
  assert.equal(await count('public.entries'), 2);
});

test('a later start removes nothing, and going back again doesn’t read twice', async () => {
  fake.mails = [3, 40, 200].map(purchase);
  await connect({ choice: 'year' });
  await syncAll();
  await call('POST', '/start-day', { choice: 'month' });
  await syncAll();
  assert.equal(await count('public.entries'), 3);
  assert.equal((await call('GET', '/start-day')).body.start.choice, 'month');
  fake.fetched = [];
  assert.deepEqual((await call('GET', '/older?choice=year')).body, { count: 0 });
  await call('POST', '/start-day', { choice: 'year' });
  await syncAll();
  assert.deepEqual(fake.fetched, []);
});

test('older mail goes on where it stopped, in parts and through Google’s limit', async () => {
  fake.mails = Array.from({ length: 230 }, (_, i) => purchase(95 + i));
  fake.mails.push(purchase(3));
  await connect();
  await syncAll();
  fake.fetched = [];
  await call('POST', '/start-day', { choice: 'year' });
  assert.deepEqual(await sync(), { saved: 100, more: true, read: 100, limited: false });
  const { total, left, added } = await older();
  assert.deepEqual([total, left, added], [230, 130, 100]);
  fake.allowance = 40;
  assert.deepEqual(await sync(), { saved: 40, more: true, read: 40, limited: true });
  assert.deepEqual(await sync(), { saved: 0, more: true, read: 0, limited: true });
  fake.allowance = Infinity;
  // A new payment doesn't wait for the old ones.
  fake.mails.push(cardPurchase(recent(0.001), 'NEW SHOP', '99.00', recent(0).slice(0, 10), '80,000.00'));
  assert.equal((await sync()).saved, 91);
  assert.equal(await count('public.entries'), 232);
  assert.equal((await older()).left, 0);
  assert.equal(new Set(fake.fetched).size, fake.fetched.length);
});

test('a later start during the first reading skips to it, and the gap is read when going back', async () => {
  fake.mails = Array.from({ length: 130 }, (_, i) => purchase(300 - i));
  fake.mails.push(purchase(3));
  await connect({ choice: 'year' });
  assert.equal((await sync()).saved, 100);
  await call('POST', '/start-day', { choice: 'quarter' });
  assert.deepEqual(await syncAll(), [1]);
  await call('POST', '/start-day', { choice: 'year' });
  await syncAll();
  assert.equal(await count('public.entries'), 131);
});

test('the schedule goes on every minute while mail waits, and otherwise every three hours', async () => {
  await db.query("select vault.create_secret('s3', 'gmail_cron')");
  const cron = async () => (await call('POST', '/cron', undefined, { 'x-cron-secret': 's3' })).body.checked;
  const lastCheck = (ago: string) => db.query(`update public.gmail_connections set checked_at = now() - interval '${ago}'`);
  fake.mails = [purchase(3), purchase(200)];
  await connect();
  assert.equal(await cron(), 1);
  assert.equal(await cron(), 0);
  await lastCheck('2 hours');
  assert.equal(await cron(), 0);
  await call('POST', '/start-day', { choice: 'year' });
  assert.equal(await cron(), 1);
  assert.equal(await count('public.entries'), 2);
  await lastCheck('2 hours');
  assert.equal(await cron(), 0);
  await lastCheck('181 minutes');
  assert.equal(await cron(), 1);
});

test('a start that makes no sense is refused, and nobody can choose for someone else', async () => {
  await connect();
  assert.equal((await call('POST', '/start-day', { choice: 'day', day: '1999-01-01' })).status, 400);
  assert.equal((await call('GET', '/older?choice=ever')).status, 400);
  assert.equal((await call('POST', '/start-day', { choice: 'year' }, {}, BEN)).status, 404);
  assert.equal((await call('GET', '/start-day', undefined, {}, BEN)).body.start, null);
  assert.equal((await call('GET', '/start-day')).body.start.choice, 'quarter');
});
