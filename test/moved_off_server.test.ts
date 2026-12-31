import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { google } from '../server/google.ts';
import { handle, type Env } from '../server/routes.ts';
import { seal } from '../server/seal.ts';
import { handleSms } from '../server/sms.ts';
import { ANN, BEN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';

const PAYMENT = 'Payment Tk 500.00 to SAMPLE SHOP is successful. Fee Tk 0.00. Balance Tk 1,500.00. TrxID AAA1BBB2CC at 10/12/2026 16:00';
/** Tables the server keeps after `delete_server_copy`: they hold no money, or only locked boxes. */
const KEPT = ['devices', 'device_gmail_keys', 'device_handoffs', 'gmail_states', 'locked_changes', 'locked_keys', 'moved_off_server'];

let db: Db, fake: FakeGoogle, env: Env;

async function gmail(method: string, path: string, body?: object) {
  const req = new Request(`https://x.example/gmail${path}`, { method, headers: { 'x-user': ANN }, ...(body && { body: JSON.stringify(body) }) });
  const res = await handle(req, env);
  return { status: res.status, body: await res.json() as any };
}
async function sms(path: string, body: object, key?: string) {
  const headers: Record<string, string> = key ? { authorization: `Bearer ${key}` } : { 'x-user': ANN };
  const res = await handleSms(new Request(`https://x.example/sms${path}`, { method: 'POST', headers, body: JSON.stringify(body) }), env);
  return { status: res.status, body: await res.json() as any };
}
async function connect(keep?: string) {
  fake.codes.add('good-code');
  const state = new URL((await gmail('POST', '/start')).body.url).searchParams.get('state')!;
  return await gmail('POST', '/finish', { code: 'good-code', state, keep });
}
const rowsOf = async (who: string) => {
  const tables = await db.query<{ t: string }>(
    "select table_name t from information_schema.columns join information_schema.tables using (table_schema, table_name) where table_schema = 'public' and column_name = 'user_id' and table_type = 'BASE TABLE'");
  const found: Record<string, number> = {};
  for (const { t } of tables) found[t] = Number((await db.query<{ n: number }>(`select count(*) n from public.${t} where user_id = $1`, [who]))[0]!.n);
  return found;
};
const stop = () => db.query(`select private.stop_server_reading('${ANN}')`);

beforeEach(async () => {
  ({ db } = await database());
  fake = new FakeGoogle();
  env = {
    db, seal: await seal(Buffer.alloc(32, 7).toString('base64')), appUrl: 'sumbeam://gmail', user: async (req) => req.headers.get('x-user') ?? undefined,
    google: google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example/gmail/callback', fetch: fake.fetch }),
  };
  for (const who of [ANN, BEN]) {
    await db.query(`insert into public.accounts (user_id, name, type, senders) values ('${who}', 'Wallet', 'wallet', '{samplepay}')`);
  }
});

test('stopping deletes the server’s Gmail and SMS keys without ending them at Google, and keeps the device’s', async () => {
  await connect();
  await connect('device');
  const key = (await sms('/key', {})).body.key;
  await stop();
  assert.deepEqual(await db.query('select * from vault.secrets'), []);
  assert.equal((await rowsOf(ANN)).gmail_connections, 0);
  assert.equal((await rowsOf(ANN)).device_gmail_keys, 1);
  assert.deepEqual(fake.revoked, [], 'Google may end every key of the client');
  assert.equal((await sms('/add', { text: PAYMENT, sender: 'SamplePay' }, key)).status, 401);
});

test('after the stop, the server reads nothing for that person, but the device still swaps its Google key', async () => {
  await stop();
  for (const [method, path] of [['POST', '/sync'], ['POST', '/rebuild'], ['GET', '/download'], ['GET', '/message?id=x'], ['GET', '/start-day'],
    ['POST', '/read-again']]) {
    assert.deepEqual(await gmail(method!, path!), { status: 410, body: { error: 'moved' } }, path);
  }
  assert.deepEqual(await connect(), { status: 410, body: { error: 'moved' } });
  assert.equal((await rowsOf(ANN)).gmail_connections, 0);
  const device = await connect('device');
  assert.equal(device.status, 200);
  assert.equal((await gmail('POST', '/pass', { refreshToken: device.body.refreshToken })).status, 200);
  assert.equal((await gmail('GET', '/status')).status, 200);
  assert.equal((await sms('/key', {})).status, 410);
  assert.equal((await sms('/paste', { text: PAYMENT })).status, 410);
  assert.equal((await sms('/stop', {})).status, 200);
  assert.equal((await rowsOf(ANN)).messages, 0);
});

test('deleting the copy needs the stop first, and leaves only sign-ins and locked boxes, of that person only', async () => {
  await sms('/paste', { text: PAYMENT, sender: 'SamplePay' });
  assert.ok((await rowsOf(ANN)).entries! > 0);
  await assert.rejects(db.query(`select private.delete_server_copy('${ANN}')`), /stop_server_reading first/);
  await stop();
  await db.query(`select private.delete_server_copy('${ANN}')`);
  for (const [table, n] of Object.entries(await rowsOf(ANN))) if (!KEPT.includes(table)) assert.equal(n, 0, table);
  assert.equal((await rowsOf(BEN)).accounts, 1);
});

test('a sign-in can’t stop, delete or see who moved', async () => {
  await db.query('set role authenticated');
  await assert.rejects(db.query(`select private.stop_server_reading('${ANN}')`), /permission denied/);
  await assert.rejects(db.query(`select private.delete_server_copy('${ANN}')`), /permission denied/);
  await assert.rejects(db.query('select * from public.moved_off_server'), /permission denied/);
});
