import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import { handleAccount } from '../server/account.ts';
import type { Db } from '../server/db.ts';
import { google } from '../server/google.ts';
import { seal } from '../server/seal.ts';
import { handleSms, type SmsEnv } from '../server/sms.ts';
import { fromOurApp, json } from '../server/web.ts';
import { ANN, BEN, database } from './database.ts';

const PAYMENT = 'Payment Tk 500.00 to SAMPLE SHOP is successful. Fee Tk 0.00. Balance Tk 1,500.00. TrxID AAA1BBB2CC at 10/12/2026 16:00';
let db: Db, env: SmsEnv;

async function call(path: string, body: unknown, who: { user?: string; key?: string } = {}) {
  const headers: Record<string, string> = { ...(who.user && { 'x-user': who.user }), ...(who.key && { authorization: `Bearer ${who.key}` }) };
  const res = await handleSms(new Request(`https://x.example/functions/v1/sms${path}`, { method: 'POST', headers, body: JSON.stringify(body) }), env);
  return { status: res.status, body: await res.json() as any };
}
const newKey = async (user = ANN): Promise<string> => (await call('/key', {}, { user })).body.key;
const saved = () => db.query<{ user_id: string; sender: string; body: string }>('select user_id, sender, body from public.messages');
const count = async (table: string) => Number((await db.query<{ n: number }>(`select count(*) n from ${table}`))[0]!.n);

beforeEach(async () => {
  ({ db } = await database());
  env = { db, seal: await seal(Buffer.alloc(32, 7).toString('base64')), user: async (req) => req.headers.get('x-user') ?? undefined };
  await db.query(`insert into public.accounts (user_id, name, type, senders) values ('${ANN}', 'Wallet', 'wallet', '{samplepay}')`);
});

test('an SMS sent with the key becomes an entry, and its text is encrypted', async () => {
  const key = await newKey();
  assert.deepEqual(await call('/add', { text: PAYMENT, sender: 'SamplePay' }, { key }), { status: 200, body: { ok: true } });
  const [row] = await saved();
  assert.equal(row!.user_id, ANN);
  assert.ok(!row!.body.includes('SAMPLE'));
  assert.match(await env.seal.open(row!.body, ANN), /SAMPLE SHOP/);
  const [entry] = await db.query<any>('select kind, amount_minor::int as amount from public.entries');
  assert.deepEqual(entry, { kind: 'spend', amount: 50000 });
});

test('login codes, offers and private messages are not saved, and the key hears nothing about it', async () => {
  const key = await newKey();
  const texts = [
    'Your OTP for payment of Tk 500.00 to SAMPLE SHOP from card ***3333 is 123456',
    'আপনার ওটিপি ১২৩৪৫৬। Tk ৫০০',
    'Get up to Tk 500 cashback this weekend!',
    'Hi, can you send me Tk 500 tomorrow?',
  ];
  for (const text of texts) assert.deepEqual((await call('/add', { text }, { key })).body, { ok: true }, text);
  assert.equal(await count('public.messages'), 0);
  assert.equal(await count('public.readings'), 0);
});

test('the key itself is never saved, and a new one ends the old one', async () => {
  const old = await newKey();
  assert.match(old, /^sumbeam_[0-9a-f]{64}$/);
  const [row] = await db.query<{ row: string }>('select sms_keys::text as row from public.sms_keys');
  assert.ok(!row!.row.includes(old.slice(8)));
  await newKey();
  assert.equal((await call('/add', { text: PAYMENT }, { key: old })).status, 401);
  assert.equal(await count('public.messages'), 0);
});

test('the key can only add: it opens nothing, and no other key works', async () => {
  const key = await newKey();
  assert.equal((await call('/key', {}, { key })).status, 401);
  assert.equal((await call('/paste', { text: PAYMENT }, { key })).status, 401);
  for (const wrong of ['', 'sumbeam_', `sumbeam_${'0'.repeat(64)}`, `${key}0`]) {
    assert.equal((await call('/add', { text: PAYMENT }, { key: wrong })).status, 401);
  }
});

test('a key that got out can’t flood the account', async () => {
  const key = await newKey();
  await db.query('update public.sms_keys set count = 300');
  assert.equal((await call('/add', { text: PAYMENT }, { key })).status, 429);
  await db.query("update public.sms_keys set counted_on = current_date - 1");
  assert.equal((await call('/add', { text: PAYMENT }, { key })).status, 200);
});

test('a phone number as the sender is not kept', async () => {
  const key = await newKey();
  await call('/add', { text: PAYMENT, sender: '+8801700000000' }, { key });
  assert.equal((await saved())[0]!.sender, '');
});

test('the same SMS pasted twice is one message, but never someone else’s', async () => {
  const first = await call('/paste', { text: PAYMENT }, { user: ANN });
  const again = await call('/paste', { text: PAYMENT }, { user: ANN });
  assert.ok(first.body.message);
  assert.equal(again.body.message, first.body.message);
  const ben = await call('/paste', { text: PAYMENT }, { user: BEN });
  assert.notEqual(ben.body.message, first.body.message);
  assert.deepEqual((await call('/paste', { text: 'Hello there' }, { user: ANN })).body, { message: null });
});

test('text that is empty, far too long or not text is refused', async () => {
  for (const text of ['', '  ', 'x'.repeat(4001), 5, null]) assert.equal((await call('/paste', { text }, { user: ANN })).status, 400);
});

test('two equal SMS may be two payments, so both are kept', async () => {
  const key = await newKey();
  for (let i = 0; i < 2; i++) await call('/add', { text: PAYMENT }, { key });
  assert.equal(await count('public.messages'), 2);
});

test('only our own web app may ask from a browser', async () => {
  const ask = (origin: string, method = 'POST') =>
    fromOurApp(new Request('https://x.example/', { method, headers: { origin } }), ['https://sumbeam.app'], async () => json({ ok: true }));
  assert.equal((await ask('https://sumbeam.app')).headers.get('access-control-allow-origin'), 'https://sumbeam.app');
  assert.equal((await ask('https://sumbeam.app', 'OPTIONS')).status, 204);
  for (const other of ['https://sumbeam.app.evil.example', 'http://sumbeam.app', 'null']) {
    for (const method of ['POST', 'OPTIONS']) assert.equal((await ask(other, method)).headers.get('access-control-allow-origin'), null);
  }
  assert.equal((await ask('https://sumbeam.app')).headers.get('cache-control'), 'no-store');
});

test('deleting an account removes everything of that person, ends Gmail and touches nobody else', async () => {
  for (const user of [ANN, BEN]) {
    await newKey(user);
    await call('/paste', { text: PAYMENT }, { user });
    const [secret] = await db.query<{ id: string }>("select vault.create_secret('token-' || $1) as id", [user]);
    await db.query('insert into public.gmail_connections (user_id, email, token_secret_id) values ($1, $2, $3)', [user, 'a@example.com', secret!.id]);
  }
  const revoked: string[] = [];
  const fakeFetch = (async (_: string, init?: RequestInit) => { revoked.push(new URLSearchParams(String(init?.body)).get('token')!); return new Response('{}'); }) as typeof fetch;
  const accountEnv = { ...env, google: google({ clientId: 'id', clientSecret: 's', redirectUri: 'https://x.example', fetch: fakeFetch }) };
  // A key whose sign-in began with an email code just now, as `server/account.ts` asks for.
  const key = `a.${Buffer.from(JSON.stringify({ amr: [{ method: 'otp', timestamp: Math.floor(Date.now() / 1000) }] })).toString('base64url')}.b`;
  const ask = (user?: string) => handleAccount(new Request('https://x.example/account/delete', { method: 'POST', headers: { authorization: `Bearer ${key}`, ...(user && { 'x-user': user }) } }), accountEnv);
  assert.equal((await ask()).status, 401);
  assert.equal((await ask(ANN)).status, 200);
  assert.deepEqual(revoked, [`token-${ANN}`]);
  const tables = await db.query<{ name: string }>("select table_name as name from information_schema.columns where table_schema = 'public' and column_name = 'user_id'");
  for (const { name } of tables) assert.equal(Number((await db.query<{ n: number }>(`select count(*) n from public.${name} where user_id = $1`, [ANN]))[0]!.n), 0, name);
  assert.equal(await count('vault.secrets'), 1);
  assert.equal((await saved()).length, 1);
  assert.equal((await saved())[0]!.user_id, BEN);
});

test('stopping ends the key, and only the person’s own', async () => {
  const [ann, ben] = [await newKey(ANN), await newKey(BEN)];
  assert.equal((await call('/stop', {})).status, 401);
  assert.equal((await call('/stop', {}, { key: ann })).status, 401); // the Shortcut's key can only add
  assert.equal((await call('/stop', {}, { user: ANN })).status, 200);
  assert.equal((await call('/add', { text: PAYMENT }, { key: ann })).status, 401);
  assert.equal((await call('/add', { text: PAYMENT }, { key: ben })).status, 200);
});

test('nothing new appears on an account that was removed, and what was there stays', async () => {
  const key = await newKey();
  await call('/add', { text: PAYMENT, sender: 'SamplePay' }, { key });
  // Apart in time, so the next SMS can't arrive in the same millisecond as the removal.
  await db.query("update public.messages set received_at = received_at - interval '1 minute'");
  await db.query("update public.accounts set status = 'removed', status_at = now() - interval '30 seconds'");
  await call('/add', { text: PAYMENT.replace('AAA1BBB2CC', 'DDD3EEE4FF').replace('16:00', '18:30'), sender: 'SamplePay' }, { key });
  assert.equal(await count('public.messages'), 2);
  assert.equal(await count('public.entries'), 1);
  assert.equal(await count('public.questions'), 0);
  await db.query("update public.accounts set status = 'open'");
  await call('/paste', { text: PAYMENT.replace('AAA1BBB2CC', 'FFF3EEE4FF').replace('16:00', '19:30'), sender: 'SamplePay' }, { user: ANN });
  assert.equal(await count('public.entries'), 3);
});

test('a removed account with a blank sender never hides an SMS from a named sender', async () => {
  await db.query(`update public.accounts set senders = '{""}', status = 'removed', status_at = now() - interval '1 day'`);
  await call('/add', { text: PAYMENT, sender: 'OtherPay' }, { key: await newKey() });
  assert.equal(await count('public.entries'), 0);
  assert.equal(await count("public.questions where type = 'new_account'"), 1);
});

test('a pasted SMS about an unknown account can be found in the question about it', async () => {
  const { body } = await call('/paste', { text: PAYMENT, sender: 'OtherPay' }, { user: ANN });
  const [asked] = await db.query<any>("select type, detail from public.questions");
  assert.equal(asked.type, 'new_account');
  assert.equal(asked.detail.newest, body.message);
});
