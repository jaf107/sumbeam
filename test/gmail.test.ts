import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, test } from 'node:test';
import { PGlite, type Transaction } from '@electric-sql/pglite';
import type { Db } from '../server/db.ts';
import { google, SCOPE } from '../server/google.ts';
import { handle, type Env } from '../server/routes.ts';
import type { Message } from '../server/reader.ts';
import { alert, bankToBank, cardPaid, cardPurchase, message } from './samples.ts';

const ANN = '00000000-0000-4000-8000-00000000000a';
const BEN = '00000000-0000-4000-8000-00000000000b';

const wrap = (pg: PGlite | Transaction): Db => ({
  query: async <T>(sql: string, params: unknown[] = []) => (await pg.query(sql, params)).rows as T[],
  transaction: async <T>(work: (db: Db) => Promise<T>) => await (pg as PGlite).transaction((tx) => work(wrap(tx))) as T,
});

async function database(): Promise<Db> {
  const pg = new PGlite();
  // Stand-ins for the parts Supabase provides.
  await pg.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema auth; create table auth.users (id uuid primary key);
    create function auth.uid() returns uuid language sql as 'select null::uuid';
    create schema vault; create table vault.secrets (id uuid primary key default gen_random_uuid(), name text, secret text);
    create view vault.decrypted_secrets as select id, name, secret as decrypted_secret from vault.secrets;
    create function vault.create_secret(s text, n text default null) returns uuid language sql as 'insert into vault.secrets (secret, name) values (s, n) returning id';
    insert into auth.users values ('${ANN}'), ('${BEN}');`);
  for (const file of ['20261225081232_core_tables', '20261225110000_gmail_sync']) {
    await pg.exec(readFileSync(new URL(`../supabase/migrations/${file}.sql`, import.meta.url), 'utf8'));
  }
  return wrap(pg);
}

/** Behaves like Google: codes work once, listings are newest first, and access can be withdrawn. */
class FakeGoogle {
  mails: Message[] = [];
  fetched: string[] = [];
  scope = SCOPE;
  withdrawn = false;
  broken = false;
  revoked: string[] = [];
  codes = new Set(['good-code']);

  fetch = (async (input: string, init?: RequestInit) => {
    const url = new URL(input);
    const body = new URLSearchParams(String(init?.body ?? ''));
    if (url.pathname === '/token') {
      if (body.get('grant_type') === 'authorization_code') {
        return this.codes.delete(body.get('code')!) ? Response.json({ access_token: 'access', refresh_token: 'refresh-1', scope: this.scope }) : Response.json({ error: 'invalid_grant' }, { status: 400 });
      }
      return this.withdrawn ? Response.json({ error: 'invalid_grant' }, { status: 400 }) : Response.json({ access_token: 'access' });
    }
    if (url.pathname === '/revoke') { this.revoked.push(body.get('token')!); return new Response('{}'); }
    if (url.pathname.endsWith('/profile')) return Response.json({ emailAddress: 'ann@example.com' });
    const id = /messages\/(.+)$/.exec(url.pathname)?.[1];
    if (id) {
      if (this.broken) return new Response('', { status: 400 });
      this.fetched.push(id);
      const m = this.mails.find((x) => x.id === id);
      if (!m) return new Response('', { status: 404 });
      return Response.json({
        id, internalDate: String(Date.parse(m.receivedAt)),
        payload: { mimeType: 'text/plain', headers: [{ name: 'From', value: `Bank <${m.sender}>` }], body: { data: Buffer.from(m.text).toString('base64url') } },
      });
    }
    const after = Number(/after:(\d+)/.exec(url.searchParams.get('q')!)![1]) * 1000;
    const hits = this.mails.filter((m) => Date.parse(m.receivedAt) > after).sort((a, b) => b.receivedAt.localeCompare(a.receivedAt));
    const start = Number(url.searchParams.get('pageToken') ?? 0);
    return Response.json({ messages: hits.slice(start, start + 60).map(({ id }) => ({ id })), ...(hits.length > start + 60 && { nextPageToken: String(start + 60) }) });
  }) as typeof fetch;
}

let db: Db, fake: FakeGoogle, env: Env;

async function call(who: string | undefined, method: string, path: string, body?: object, headers: Record<string, string> = {}) {
  const req = new Request(`https://x.example/gmail${path}`, { method, headers: { ...headers, ...(who && { 'x-user': who }) }, ...(body && { body: JSON.stringify(body) }) });
  const res = await handle(req, env);
  return { status: res.status, body: res.status === 302 ? { location: res.headers.get('location') } : await res.json() as any };
}
async function connect(who = ANN) {
  const { body } = await call(who, 'POST', '/start');
  const state = new URL(body.url).searchParams.get('state')!;
  return await call(who, 'POST', '/finish', { code: 'good-code', state });
}
const count = async (table: string) => Number((await db.query<{ n: number }>(`select count(*) n from ${table}`))[0]!.n);
const recent = (days: number) => new Date(Date.now() - days * 86_400_000).toISOString();

beforeEach(async () => {
  db = await database();
  fake = new FakeGoogle();
  env = {
    db, appUrl: 'sumbeam://gmail', user: async (req) => req.headers.get('x-user') ?? undefined,
    google: google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example/gmail/callback', fetch: fake.fetch }),
  };
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Bank A', 'bank', '{1111}'), ('${ANN}', 'Bank B', 'bank', '{2222}'), ('${ANN}', 'Card A', 'card', '{3333}')`);
});

test('connecting asks Google for read-only mail and stores the access in the vault', async () => {
  const { body } = await call(ANN, 'POST', '/start');
  const url = new URL(body.url);
  assert.equal(url.searchParams.get('scope'), SCOPE);
  const back = await call(undefined, 'GET', `/callback?code=good-code&state=${url.searchParams.get('state')}`);
  assert.match(back.body.location, /^sumbeam:\/\/gmail\?code=good-code&state=/);
  assert.deepEqual((await connect()).body, { email: 'ann@example.com' });
  const [row] = await db.query<any>('select c.email, s.secret from public.gmail_connections c join vault.secrets s on s.id = c.token_secret_id');
  assert.deepEqual(row, { email: 'ann@example.com', secret: 'refresh-1' });
});

test('a connection started by one person cannot be finished by another, or twice', async () => {
  const { body } = await call(ANN, 'POST', '/start');
  const state = new URL(body.url).searchParams.get('state')!;
  assert.equal((await call(BEN, 'POST', '/finish', { code: 'good-code', state })).status, 400);
  assert.equal((await call(ANN, 'POST', '/finish', { code: 'good-code', state })).status, 200);
  assert.equal((await call(ANN, 'POST', '/finish', { code: 'good-code', state })).status, 400);
  assert.equal(await count('public.gmail_connections'), 1);
});

test('an expired start is refused, and so is a person who left the mail box unticked', async () => {
  const { body } = await call(ANN, 'POST', '/start');
  await db.query("update public.gmail_states set expires_at = now() - interval '1 second'");
  assert.equal((await call(ANN, 'POST', '/finish', { code: 'good-code', state: new URL(body.url).searchParams.get('state') })).body.error, 'expired');
  fake.scope = 'openid';
  assert.equal((await connect()).body.error, 'permission_missing');
  assert.equal(await count('vault.secrets'), 0);
});

test('nobody gets in without signing in, and the schedule needs its secret', async () => {
  for (const path of ['/start', '/finish', '/sync', '/rebuild', '/disconnect']) assert.equal((await call(undefined, 'POST', path)).status, 401);
  assert.equal((await call(undefined, 'POST', '/cron')).status, 403);
  await db.query("select vault.create_secret('s3', 'gmail_cron')");
  assert.equal((await call(undefined, 'POST', '/cron', undefined, { 'x-cron-secret': 'wrong' })).status, 403);
  assert.deepEqual((await call(undefined, 'POST', '/cron', undefined, { 'x-cron-secret': 's3' })).body, { checked: 0, failed: 0 });
});

test('a sync saves transactions only, once, and turns a bill payment into one transfer', async () => {
  await connect();
  const paid = new Date(Date.now() - 2 * 86_400_000);
  const printed = paid.toISOString().slice(0, 10);
  fake.mails = [
    cardPurchase(recent(3), 'SAMPLE SHOP', '1,200.00', printed, '48,800.00'),
    bankToBank(paid.toISOString(), '5,000.00', '20,000.00'),
    message('bank@bank-a.example', recent(1), 'Your OTP is 123456 for a transaction of BDT 900.00 on card ***3333. Do not share it.'),
    message('shop@shop.example', recent(1), 'Thanks for your order! Total paid: Tk 450. Your payment was received.'),
  ];
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 2, more: false } });
  assert.deepEqual((await db.query<any>('select kind, amount_minor::int as amount from public.entries order by happened_at')).map((e) => [e.kind, e.amount]), [['spend', 120000], ['transfer', 500000]]);
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 0, more: false } });
  assert.equal(await count('public.messages'), 2);
  assert.equal(await count('public.entries'), 2);
});

test('a long first import runs in parts, oldest first, and misses nothing', async () => {
  await connect();
  fake.mails = Array.from({ length: 230 }, (_, i) => cardPurchase(recent(80 - i / 4), `SHOP ${i}`, `${100 + i}.00`, recent(80 - i / 4).slice(0, 10), `${90_000 - i}.00`));
  const runs = [];
  for (let more = true; more;) {
    const { body } = await call(ANN, 'POST', '/sync');
    runs.push(body.result.saved);
    more = body.result.more;
  }
  assert.deepEqual(runs, [100, 100, 30]);
  assert.equal(await count('public.messages'), 230);
  assert.equal(new Set(fake.fetched).size, fake.fetched.length);
});

test('matching again keeps the entry, its category and its answered questions', async () => {
  await connect();
  fake.mails = [cardPurchase(recent(3), 'SAMPLE SHOP', '1,200.00', recent(3).slice(0, 10), '48,800.00')];
  await call(ANN, 'POST', '/sync');
  const [entry] = await db.query<{ id: string }>('select id from public.entries');
  await db.query(`insert into public.categories (user_id, name) values ('${ANN}', 'Food')`);
  await db.query(`insert into public.entry_categories (user_id, entry_id, category_id, amount_minor) select '${ANN}', $1, id, 120000 from public.categories`, [entry!.id]);
  await db.query(`insert into public.questions (user_id, type, key, detail, answer) values ('${ANN}', 'unclear', 'old', '{}', '"yes"'), ('${ANN}', 'unclear', 'stale', '{}', null)`);
  // An SMS copy of the same purchase that reached the phone a minute earlier.
  await db.query(`insert into public.messages (user_id, channel, sender, external_id, received_at, body)
    select user_id, 'sms', 'BANK-A', 's1', received_at - interval '1 minute', body from public.messages`);
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual((await db.query('select id from public.entries')), [{ id: entry!.id }]);
  assert.equal(await count('public.entry_messages'), 2);
  assert.equal(await count('public.entry_categories'), 1);
  assert.deepEqual((await db.query<any>('select key from public.questions')).map((q) => q.key), ['old']);
});

test('an account that is not set up is asked about once, then its entries appear', async () => {
  await connect();
  await db.query("delete from public.accounts where name = 'Card A'");
  fake.mails = [5, 4, 3].map((d, i) => cardPurchase(recent(d), `SHOP ${i}`, `${100 + i}.00`, recent(d).slice(0, 10), `${900 - i}.00`));
  await call(ANN, 'POST', '/sync');
  assert.equal(await count('public.entries'), 0);
  const asked = await db.query<any>('select type, detail from public.questions');
  assert.deepEqual(asked, [{ type: 'new_account', detail: { tail: '3333', sender: 'noreply@bank-a.example', messages: 3 } }]);
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card A', 'card', '{3333}')`);
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count('public.entries'), 3);
  assert.equal((await db.query("select 1 from public.questions where type = 'new_account'")).length, 0);
});

test('when Google access ends the person is asked to reconnect and nothing is lost', async () => {
  await connect();
  fake.withdrawn = true;
  assert.deepEqual(await call(ANN, 'POST', '/sync'), { status: 409, body: { error: 'reconnect' } });
  assert.equal((await call(ANN, 'GET', '/status')).body.connection.last_error, 'reconnect');
  fake.withdrawn = false;
  fake.codes.add('good-code');
  assert.equal((await connect()).status, 200);
  assert.equal(await count('vault.secrets'), 1);
  assert.equal((await call(ANN, 'POST', '/sync')).status, 200);
});

test('a run that stops after saving is repaired by the next one', async () => {
  await connect();
  fake.mails = [cardPaid(recent(3), '700.00', recent(3).slice(0, 10), '40,000.00')];
  await db.query('alter table public.entries add constraint boom check (amount_minor < 0) not valid');
  assert.equal((await call(ANN, 'POST', '/sync')).status, 502);
  assert.deepEqual([await count('public.messages'), await count('public.entries')], [1, 0]);
  await db.query('alter table public.entries drop constraint boom');
  await call(ANN, 'POST', '/sync');
  assert.equal(await count('public.entries'), 1);
});

test('two runs at once do not overlap', async () => {
  await connect();
  await db.query("update public.gmail_connections set busy_until = now() + interval '1 minute'");
  assert.equal((await call(ANN, 'POST', '/sync')).body.result, 'busy');
  assert.equal((await call(BEN, 'POST', '/sync')).body.result, 'not_connected');
});

test('saved messages hide long numbers, and disconnecting removes the access but keeps the history', async () => {
  await connect();
  const mail = alert(recent(3), 'Transfer', '300.00', 'Debit', recent(3).slice(0, 10), 'To 01700000123');
  fake.mails = [mail];
  await call(ANN, 'POST', '/sync');
  const [saved] = await db.query<{ body: string }>('select body from public.messages');
  assert.match(saved!.body, /\*{7}0123/);
  await call(ANN, 'POST', '/disconnect');
  assert.deepEqual(fake.revoked, ['refresh-1']);
  assert.deepEqual([await count('public.gmail_connections'), await count('vault.secrets'), await count('public.messages')], [0, 0, 1]);
});

test('an email the reader can’t handle doesn’t stop the ones after it', async () => {
  await connect();
  const good = cardPurchase(recent(1), 'SAMPLE SHOP', '1,200.00', recent(1).slice(0, 10), '48,800.00');
  fake.mails = [message('bank@bank-a.example', recent(2), `BDT ${'9'.repeat(400)} debited from card ***3333. \u0000`), good];
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 1, more: false } });
});

test('many unsaved emails in a few minutes don’t hold up the ones after them', async () => {
  await connect();
  const start = Date.now() - 86_400_000;
  const at = (seconds: number) => new Date(start + seconds * 1000).toISOString();
  fake.mails = Array.from({ length: 150 }, (_, i) => message('shop@shop.example', at(i), `Total paid: Tk ${i + 1}.`));
  fake.mails.push(cardPurchase(at(200), 'SAMPLE SHOP', '1,200.00', at(0).slice(0, 10), '48,800.00'));
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.more, true);
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body.result, { saved: 1, more: false });
});

test('the log never quotes what was being saved', async () => {
  const logged: string[] = [];
  const before = console.error;
  console.error = (line: string) => { logged.push(line); };
  try {
    env.db = { ...db, transaction: () => Promise.reject(new Error('invalid input: "BDT 500 at SAMPLE SHOP"')) };
    assert.equal((await call(ANN, 'POST', '/rebuild')).status, 502);
  } finally {
    console.error = before;
  }
  assert.doesNotMatch(logged.join(), /SAMPLE/);
});
