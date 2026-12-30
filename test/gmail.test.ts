import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { google, SCOPE } from '../server/google.ts';
import { handle, type Env } from '../server/routes.ts';
import { read, readerVersion } from '../server/reader.ts';
import { seal } from '../server/seal.ts';
import { ANN, BEN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';
import { alert, bankToBank, bankToCard, cardPaid, cardPurchase, message, type Sample } from './samples.ts';

const KEY = Buffer.alloc(32, 7).toString('base64');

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
  ({ db } = await database());
  fake = new FakeGoogle();
  env = {
    db, seal: await seal(KEY), appUrl: 'sumbeam://gmail', user: async (req) => req.headers.get('x-user') ?? undefined,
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

test('a connection the iPhone or Mac app started goes back to the app', async () => {
  const { body } = await call(ANN, 'POST', '/start', { back: 'app' });
  const state = new URL(body.url).searchParams.get('state')!;
  const back = await call(undefined, 'GET', `/callback?code=good-code&state=${state}`);
  assert.match(back.body.location, /^app\.sumbeam:\/\/gmail\?code=good-code&state=app-/);
  assert.equal((await call(ANN, 'POST', '/finish', { code: 'good-code', state })).status, 200);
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
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 2, more: false, read: 4, limited: false } });
  assert.deepEqual((await db.query<any>('select kind, amount_minor::int as amount from public.entries order by happened_at')).map((e) => [e.kind, e.amount]), [['spend', 120000], ['transfer', 500000]]);
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 0, more: false, read: 0, limited: false } });
  assert.equal(await count('public.messages'), 2);
  assert.equal(await count('public.entries'), 2);
});

test('a purchase in any currency is found, even by a bank that never writes the word amount', async () => {
  await connect();
  fake.mails = [
    cardPurchase(recent(3), 'SAMPLE CAFE', '16.00', recent(3).slice(0, 10), '48,800.00', 'SAR'),
    message('alerts@bank-c.example', recent(2), 'Your card ***3333 was charged SGD 50.00 at SAMPLE SCHOOL.'),
  ];
  await call(ANN, 'POST', '/sync');
  assert.deepEqual((await db.query<any>('select currency, amount_minor::int as amount from public.entries order by happened_at')).map((e) => [e.currency, e.amount]), [['SAR', 1600], ['SGD', 5000]]);
});

test('an SMS the Shortcut sent on as an email is saved once, as an SMS, at the time it came', async () => {
  await connect();
  const came = new Date(Date.now() - 86_400_000);
  came.setMilliseconds(0);
  const sent = new Date(came.getTime() + 30 * 60_000).toISOString();
  fake.mails = [message('me', sent, `From: SampleWallet\nAt: ${came.toISOString()}\nMessage: You have received Tk 500.00 from 01*******99. Balance Tk 1,200.00. TrxID ABC123XYZ9`)];
  await call(ANN, 'POST', '/sync');
  await call(ANN, 'POST', '/sync');
  const saved = await db.query<any>('select channel, sender, received_at from public.messages');
  assert.deepEqual(saved.map((m) => [m.channel, m.sender, new Date(m.received_at).toISOString()]), [['sms', 'SampleWallet', came.toISOString()]]);
});

test('searching all mail again adds only what was missed and keeps a new name', async () => {
  await connect();
  const seen = cardPurchase(recent(3), 'SAMPLE SHOP', '1,200.00', recent(3).slice(0, 10), '48,800.00');
  const missed = cardPurchase(recent(20), 'SAMPLE CAFE', '16.00', recent(20).slice(0, 10), '50,000.00', 'SAR');
  fake.mails = [seen];
  await call(ANN, 'POST', '/sync');
  await db.query(`insert into public.corrections (user_id, entry_id, changed, party) select user_id, id, '{party}', 'My shop' from public.entries`);
  fake.mails = [seen, missed];
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.saved, 0);

  await db.query(readFileSync('supabase/migrations/20261227020000_search_mail_again.sql', 'utf8'));
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.saved, 1);
  await call(ANN, 'POST', '/sync');
  assert.deepEqual((await db.query<any>('select party from public.shown_entries order by happened_at')).map((e) => e.party), ['SAMPLE CAFE', 'My shop']);
});

test('reading a period again adds only what was missed, once, and keeps what the person changed', async () => {
  await connect();
  const seen = cardPurchase(recent(3), 'SAMPLE SHOP', '1,200.00', recent(3).slice(0, 10), '48,800.00');
  const missed = cardPurchase(recent(20), 'SAMPLE CAFE', '16.00', recent(20).slice(0, 10), '50,000.00', 'SAR');
  fake.mails = [seen];
  await call(ANN, 'POST', '/sync');
  await db.query(`insert into public.corrections (user_id, entry_id, changed, party) select user_id, id, '{party}', 'My shop' from public.entries`);
  fake.mails = [seen, missed];
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.saved, 0, 'an email that came late is behind what was read');

  await db.query(`update public.gmail_connections set busy_until = now() + interval '1 minute'`);
  assert.equal((await call(ANN, 'POST', '/read-again', { day: recent(30).slice(0, 10) })).status, 409);
  await db.query('update public.gmail_connections set busy_until = null');
  const again = await call(ANN, 'POST', '/read-again', { day: recent(30).slice(0, 10) });
  assert.equal(again.status, 200);
  assert.match(again.body.start.checked, /^\d{4}-\d\d-\d\dT/);
  assert.equal(again.body.start.reading, true);
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.saved, 1);
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.saved, 0);
  assert.equal(await count('public.messages'), 2);
  assert.deepEqual((await db.query<any>('select party from public.shown_entries order by happened_at')).map((e) => e.party), ['SAMPLE CAFE', 'My shop']);

  assert.equal((await call(ANN, 'POST', '/read-again', { day: '2999-01-01' })).status, 400);
  assert.equal((await call(BEN, 'POST', '/read-again', { day: recent(7).slice(0, 10) })).status, 404);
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

test('when Google wants a pause, what was read is kept and the next run goes on from there', async () => {
  await connect();
  fake.mails = Array.from({ length: 60 }, (_, i) => cardPurchase(recent(80 - i), `SHOP ${i}`, `${100 + i}.00`, recent(80 - i).slice(0, 10), `${90_000 - i}.00`));
  fake.allowance = 40;
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 40, more: true, read: 40, limited: true } });
  assert.equal(await count('public.entries'), 40);
  assert.equal((await call(ANN, 'GET', '/status')).body.connection.last_error, null);
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 0, more: true, read: 0, limited: true } });
  fake.allowance = Infinity;
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 20, more: false, read: 20, limited: false } });
  assert.equal(await count('public.messages'), 60);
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
  await db.query(`with sms as (
      insert into public.messages (user_id, channel, sender, external_id, received_at, body)
      select user_id, 'sms', 'BANK-A', 's1', received_at - interval '1 minute', body from public.messages returning id, user_id)
    insert into public.readings select sms.id, sms.user_id, r.result, r.reader_version from sms, public.readings r`);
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
  assert.deepEqual(asked, [{ type: 'new_account', detail: { tail: '3333', sender: 'noreply@bank-a.example', messages: 3, newest: asked[0].detail.newest, name: 'Bank-a card', isCard: true } }]);
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card A', 'card', '{3333}')`);
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count('public.entries'), 3);
  assert.equal((await db.query("select 1 from public.questions where type = 'new_account'")).length, 0);
});

test('a bank account is not called a card because the email of the card it paid came first', async () => {
  await connect();
  await db.query('delete from public.accounts');
  const at = Date.now() - 2 * 86_400_000;
  const [first, second] = [0, 1000].map((later) => new Date(at + later).toISOString()) as [string, string];
  fake.mails = [cardPaid(first, '4,000.00', first.slice(0, 10), '96,000.00'), bankToCard(second, '4,000.00', '60,000.00')];
  await call(ANN, 'POST', '/sync');
  const asked = await db.query<any>("select detail from public.questions where type = 'new_account'");
  const bank = asked.find((q) => q.detail.tail === '1111');
  assert.deepEqual([bank.detail.isCard, bank.detail.name], [false, 'Bank-a']);
});

test('people who paid their share are asked about together, and a later one is asked about alone', async () => {
  await connect();
  const day = (n: number) => recent(n).slice(0, 10).split('-').reverse().join('/');
  const share = (n: number, id: string) => alert(recent(n), 'TRANSFER', '1,000.00', 'Credit', day(n), `APP : ${id};1000000${n} / TrnUniqueId:${id}0000000000`);
  fake.mails = [cardPurchase(recent(6), 'SAMPLE GRILL', '4,000.00', recent(6).slice(0, 10), '96,000.00'), share(5, 'AB1'), share(4, 'AB2')];
  await call(ANN, 'POST', '/sync');
  const asked = () => db.query<any>('select id, type, detail from public.questions where answer is null');
  const [together] = await asked();
  assert.deepEqual([together.type, together.detail.parts.length], ['shared_payment', 2]);
  await db.query(`update public.questions set answer = '{"chose":"Yes"}', answered_at = now() where id = $1`, [together.id]);
  fake.mails.push(share(0, 'AB3'));
  await call(ANN, 'POST', '/sync');
  const [alone, ...none] = await asked();
  assert.deepEqual([alone.type, alone.detail.purchases, none], ['possible_payback', [together.detail.purchase], []]);
});

test('a purchase in dollars without a taka balance has about a cost', async () => {
  await connect();
  fake.mails = [cardPurchase(recent(3), 'SOFTWARE CO', '20.00', recent(3).slice(0, 10), '50,000.00', 'USD')];
  await call(ANN, 'POST', '/sync');
  assert.deepEqual(await db.query('select taka_minor::int as taka, taka_is_rough from public.shown_entries'), [{ taka: 250000, taka_is_rough: true }]);
});

/** What the app sends for a tap on "Merge", and for its Undo. */
const merge = (from: string, into: string) => db.query("update public.accounts a set status = 'merged', merged_into = b.id from public.accounts b where a.name = $1 and b.name = $2", [from, into]);
const unmerge = (name: string) => db.query("update public.accounts set status = 'open', merged_into = null where name = $1", [name]);
const about = async (name: string) => (await db.query("select 1 from public.entries e join public.accounts a on a.id in (e.from_account, e.to_account) where a.name = $1", [name])).length;

/** Three card purchases: two from an account ending in 3333 and one that shows only `ending`. */
const mixed = (ending: string) => [5, 4, 3].map((d, i) => {
  const mail = cardPurchase(recent(d), `SHOP ${i}`, `${100 + i}.00`, recent(d).slice(0, 10), `${900 - i}.00`);
  return i === 1 ? JSON.parse(JSON.stringify(mail).replaceAll('3333', ending)) as Sample : mail;
});

test('three and four digits of one account are asked about once', async () => {
  await connect();
  await db.query("delete from public.accounts where name = 'Card A'");
  fake.mails = mixed('333');
  await call(ANN, 'POST', '/sync');
  const asked = await db.query<any>("select detail from public.questions where type = 'new_account'");
  assert.deepEqual(asked.map((q) => [q.detail.tail, q.detail.messages]), [['3333', 3]]);
});

test('different endings from one bank stay two accounts', async () => {
  await connect();
  await db.query("delete from public.accounts where name = 'Card A'");
  fake.mails = mixed('4444');
  await call(ANN, 'POST', '/sync');
  const asked = await db.query<any>("select detail from public.questions where type = 'new_account'");
  assert.deepEqual(asked.map((q) => q.detail.tail).sort(), ['3333', '4444']);
});

test('merging moves every entry to one account, new mail follows, and Undo puts it back', async () => {
  await connect();
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card B', 'card', '{4444}'), ('${ANN}', 'Card C', 'card', '{5555}')`);
  fake.mails = mixed('4444');
  await call(ANN, 'POST', '/sync');
  assert.deepEqual([await about('Card A'), await about('Card B')], [2, 1]);
  await merge('Card B', 'Card A');
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual([await about('Card A'), await about('Card B')], [3, 0]);
  const shown = await db.query<any>('select tails[1] as tail, count(*)::int as emails from public.entry_messages group by 1 order by 1');
  assert.deepEqual(shown.map((s) => [s.tail, s.emails]), [['3333', 2], ['4444', 1]]); // each number still knows its own emails
  await merge('Card A', 'Card C'); // in two steps
  const later = cardPurchase(recent(0), 'LATER SHOP', '555.00', recent(0).slice(0, 10), '345.00');
  fake.mails.push({ ...later, text: later.text.replace('3333', '4444') });
  await call(ANN, 'POST', '/sync');
  assert.deepEqual([await about('Card A'), await about('Card B')], [0, 0]);
  assert.equal(await about('Card C'), 4);
  assert.equal((await db.query("select 1 from public.questions where type = 'new_account'")).length, 0);
  await unmerge('Card A');
  await unmerge('Card B');
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual([await about('Card A'), await about('Card B'), await about('Card C')], [2, 2, 0]);
});

test('after a merge, new mail about any of its numbers or senders lands on the one account', async () => {
  await connect();
  await db.query(`insert into public.accounts (user_id, name, type, tails, senders) values ('${ANN}', 'Card B', 'card', '{4444}', '{}'), ('${ANN}', 'By sender', 'bank', '{}', '{notes@bank-a.example}')`);
  await call(ANN, 'POST', '/sync');
  await merge('Card B', 'Card A');
  await merge('By sender', 'Card A');
  const today = recent(0).slice(0, 10);
  const second = cardPurchase(recent(0), 'SHOP Y', '180.00', today, '620.00');
  second.text = second.text.replace('3333', '4444');
  const third = message('notes@bank-a.example', recent(0), 'Tk 210.00 was debited from your account at SAMPLE SHOP. Your balance is Tk 700.00.');
  // The first mail about each comes only after the merge, one sync at a time.
  for (const [i, mail] of [cardPurchase(recent(0), 'SHOP X', '150.00', today, '800.00'), second, third].entries()) {
    fake.mails.push(mail);
    await call(ANN, 'POST', '/sync');
    assert.equal(await about('Card A'), i + 1);
  }
  assert.deepEqual([await about('Card B'), await about('By sender')], [0, 0]);
  assert.equal((await db.query("select 1 from public.questions where type = 'new_account'")).length, 0);
  // Every number stays stored where it was, so they can be separated again.
  assert.deepEqual((await db.query<any>("select tails, senders from public.accounts where status = 'merged' order by name")).map((a) => [a.tails, a.senders]), [[[], ['notes@bank-a.example']], [['4444'], []]]);
});

test('a new name and kind stay through later syncs, and the same emails add nothing twice', async () => {
  await connect();
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card B', 'card', '{4444}')`);
  fake.mails = mixed('4444');
  await call(ANN, 'POST', '/sync');
  await db.query("update public.accounts set name = 'My debit card', type = 'bank' where name = 'Card B'");
  const accounts = () => db.query('select id, name, type, tails, merged_into from public.accounts order by id');
  const [before, entries] = [await accounts(), await count('public.entries')];
  const later = cardPurchase(recent(0), 'LATER SHOP', '555.00', recent(0).slice(0, 10), '345.00');
  fake.mails.push({ ...later, text: later.text.replace('3333', '4444') });
  await call(ANN, 'POST', '/sync');
  await call(ANN, 'POST', '/sync');
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual(await accounts(), before);
  assert.equal(await about('My debit card'), 2);
  assert.equal(await count('public.entries'), entries + 1);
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
  const [saved] = await db.query<{ id: string; body: string }>('select id, body from public.messages');
  const text = (await call(ANN, 'GET', `/message?id=${saved!.id}`)).body.text;
  assert.match(text, /\*{7}0123/);
  await call(ANN, 'POST', '/disconnect');
  assert.deepEqual(fake.revoked, ['refresh-1']);
  assert.deepEqual([await count('public.gmail_connections'), await count('vault.secrets'), await count('public.messages')], [0, 0, 1]);
});

/** Runs what the database runs every night. */
const cleanUp = () => db.query('select private.clean_up()');
const save = async (...mails: Sample[]) => {
  await connect();
  fake.mails = mails;
  await call(ANN, 'POST', '/sync');
};
const purchase = (days = 3) => cardPurchase(recent(days), 'SAMPLE SHOP', '1,200.00', recent(days).slice(0, 10), '48,800.00');

test('message text is unreadable in the database, and only its owner can open it', async () => {
  await save(purchase());
  const [saved] = await db.query<{ id: string; body: string }>('select id, body from public.messages');
  assert.doesNotMatch(saved!.body, /SAMPLE|1,200/);
  assert.doesNotMatch(Buffer.from(saved!.body, 'base64').toString('latin1'), /SAMPLE|1,200/);
  assert.match((await call(ANN, 'GET', `/message?id=${saved!.id}`)).body.text, /SAMPLE SHOP/);
  assert.equal((await call(BEN, 'GET', `/message?id=${saved!.id}`)).status, 404);
  await assert.rejects(env.seal.open(saved!.body, BEN));
  await assert.rejects((await seal(Buffer.alloc(32, 8).toString('base64'))).open(saved!.body, ANN));
});

test('after 90 days the text is gone and the entry stays', async () => {
  await save(purchase());
  await db.query("update public.messages set received_at = now() - interval '91 days'");
  await cleanUp();
  const [saved] = await db.query<{ id: string; body: string | null }>('select id, body from public.messages');
  assert.equal(saved!.body, null);
  assert.equal((await call(ANN, 'GET', `/message?id=${saved!.id}`)).body.text, null);
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count('public.entries'), 1);
});

test('reading messages again never overwrites a correction', async () => {
  await save(purchase());
  await db.query(`insert into public.corrections (entry_id, user_id, changed, party, amount_minor, note)
    select id, user_id, '{party,amount_minor,note}', 'My Shop', 110000, null from public.entries`);
  await call(ANN, 'POST', '/rebuild');
  const shown = await db.query('select party, amount_minor::int as amount, kind from public.shown_entries');
  assert.deepEqual(shown, [{ party: 'My Shop', amount: 110000, kind: 'spend' }]);
  assert.deepEqual(await db.query('select party, amount_minor::int as amount from public.entries'), [{ party: 'SAMPLE SHOP', amount: 120000 }]);
});

test('when two entries turn out to be one payment, what the person did on either is kept', async () => {
  await save(purchase());
  // A second entry for the same payment, made from a later copy before the two were joined.
  const [copy] = await db.query<{ id: string }>(`insert into public.messages (user_id, channel, sender, external_id, received_at, body)
    select user_id, 'sms', 'BANK-A', 's1', received_at + interval '1 minute', body from public.messages returning id`);
  await db.query('insert into public.readings select $1, user_id, result, reader_version from public.readings', [copy!.id]);
  const [second] = await db.query<{ id: string }>(`insert into public.entries (user_id, key, kind, amount_minor, happened_at)
    values ('${ANN}', $1, 'spend', 120000, now()) returning id`, [copy!.id]);
  await db.query(`insert into public.entry_messages values ('${ANN}', $1, $2)`, [second!.id, copy!.id]);
  await db.query(`insert into public.corrections (entry_id, user_id, changed, note) values ($1, '${ANN}', '{note}', 'mine')`, [second!.id]);
  await db.query(`insert into public.categories (user_id, name) values ('${ANN}', 'Food')`);
  await db.query(`insert into public.entry_categories (user_id, entry_id, category_id, amount_minor) select '${ANN}', $1, id, 120000 from public.categories`, [second!.id]);
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual(await db.query('select party, note from public.shown_entries'), [{ party: 'SAMPLE SHOP', note: 'mine' }]);
  assert.equal(await count('public.entry_categories'), 1);
});

test('a deleted entry can come back for 30 days, then only the fact that it was handled is left', async () => {
  await save(purchase());
  await db.query("insert into public.corrections (entry_id, user_id, deleted_at) select id, user_id, now() - interval '29 days' from public.entries");
  await cleanUp();
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count('public.entries'), 1);

  await db.query("update public.corrections set deleted_at = now() - interval '31 days'");
  await cleanUp();
  await call(ANN, 'POST', '/sync');
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual([await count('public.entries'), await count('public.readings'), await count('public.corrections')], [0, 0, 0]);
  assert.deepEqual(await db.query('select sender, body, erased_at is not null as erased from public.messages'), [{ sender: '', body: null, erased: true }]);
});

test('nothing is asked about a deleted entry', async () => {
  const same = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
  await save(message('alerts@bank-a.example', recent(2), same), message('alerts@bank-a.example', new Date(Date.parse(recent(2)) + 60_000).toISOString(), same));
  assert.equal(await count("public.questions where type = 'possible_duplicate'"), 1);
  await db.query('insert into public.corrections (entry_id, user_id, deleted_at) select id, user_id, now() from public.entries order by happened_at desc limit 1');
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count("public.questions where type = 'possible_duplicate'"), 0);
});

test('a removed account’s open questions go, answered ones stay, and Undo brings them back', async () => {
  const same = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
  await save(message('alerts@bank-a.example', recent(2), same), message('alerts@bank-a.example', new Date(Date.parse(recent(2)) + 60_000).toISOString(), same));
  await db.query(`insert into public.questions (user_id, type, key, detail, answer) values ('${ANN}', 'possible_reversal', 'answered', '{}', '"yes"')`);
  const open = () => count("public.questions where type = 'possible_duplicate'");
  assert.equal(await open(), 1);
  await db.query("update public.accounts set status = 'removed', status_at = now() where name = 'Card A'");
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await open(), 0);
  assert.equal(await count("public.questions where key = 'answered'"), 1);
  await db.query("update public.accounts set status = 'open', status_at = now() where name = 'Card A'");
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await open(), 1);
});

test('a closed card keeps its entries and questions, and a purchase after closing asks once', async () => {
  const same = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
  await save(message('alerts@bank-a.example', recent(3), same), message('alerts@bank-a.example', new Date(Date.parse(recent(3)) + 60_000).toISOString(), same),
    message('alerts@bank-a.example', recent(2), 'You spent BDT 400 at OTHER SHOP. Card ***3333'));
  await db.query("update public.accounts set status = 'closed', status_at = $1 where name = 'Card A'", [recent(2.5)]);
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count('public.entries'), 3);
  assert.equal(await count("public.questions where type = 'possible_duplicate'"), 1);
  assert.equal(await count("public.questions where type = 'card_closed'"), 1);
  await db.query("update public.accounts set status = 'removed' where name = 'Card A'");
  await call(ANN, 'POST', '/rebuild');
  assert.equal(await count("public.questions where type in ('possible_duplicate', 'card_closed')"), 0);
});

test('better rules read saved messages again, but only while their text is kept', async () => {
  await save(purchase(3), cardPurchase(recent(2), 'OTHER SHOP', '300.00', recent(2).slice(0, 10), '48,500.00'));
  const wrong = JSON.stringify(read('Your OTP is 123456.', recent(1)));
  await db.query('update public.readings set reader_version = $2, result = $1::text::jsonb', [wrong, readerVersion - 1]);
  await db.query("update public.messages set body = null where received_at < now() - interval '60 hours'");
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual(await db.query('select party from public.entries'), [{ party: 'OTHER SHOP' }]);
});

test('many saved messages are read again a few at a time, until all are done', async () => {
  await connect();
  fake.mails = Array.from({ length: 90 }, (_, i) => cardPurchase(recent(2 + i / 2), `SHOP ${i}`, `${100 + i}.00`, recent(2 + i / 2).slice(0, 10), '48,800.00'));
  await call(ANN, 'POST', '/sync');
  const rows = await db.query('select id, key from public.entries order by id');
  await db.query('update public.readings set reader_version = $1, pieces = null', [readerVersion - 1]);
  const old = () => count(`public.readings where reader_version < ${readerVersion}`);
  const left = [];
  for (let more = true; more; left.push(await old())) more = (await call(ANN, 'POST', '/sync')).body.result.more;
  assert.deepEqual(left, [50, 10, 0]);
  assert.equal(await count('public.readings where pieces is null'), 0);
  assert.deepEqual(await db.query('select id, key from public.entries order by id'), rows);
});

test('an email the reader can’t handle doesn’t stop the ones after it', async () => {
  await connect();
  const good = cardPurchase(recent(1), 'SAMPLE SHOP', '1,200.00', recent(1).slice(0, 10), '48,800.00');
  fake.mails = [message('bank@bank-a.example', recent(2), `BDT ${'9'.repeat(400)} debited from card ***3333. \u0000`), good];
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body, { result: { saved: 1, more: false, read: 2, limited: false } });
});

test('many unsaved emails in a few minutes don’t hold up the ones after them', async () => {
  await connect();
  const start = Date.now() - 86_400_000;
  const at = (seconds: number) => new Date(start + seconds * 1000).toISOString();
  fake.mails = Array.from({ length: 150 }, (_, i) => message('shop@shop.example', at(i), `Total paid: Tk ${i + 1}.`));
  fake.mails.push(cardPurchase(at(200), 'SAMPLE SHOP', '1,200.00', at(0).slice(0, 10), '48,800.00'));
  assert.equal((await call(ANN, 'POST', '/sync')).body.result.more, true);
  assert.deepEqual((await call(ANN, 'POST', '/sync')).body.result, { saved: 1, more: false, read: 53, limited: false });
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

test('a changed message key never loses an entry', async () => {
  await save(purchase());
  await db.query('update public.readings set reader_version = $1', [readerVersion - 1]);
  env.seal = await seal(Buffer.alloc(32, 9).toString('base64'));
  assert.equal((await call(ANN, 'POST', '/rebuild')).status, 200);
  assert.equal(await count('public.entries'), 1);
});

test('a bank’s printed balance becomes the account’s amount, but a card’s limit never does', async () => {
  await connect();
  fake.mails = [
    cardPurchase(recent(2), 'SAMPLE CAFE', '100.00', recent(2).slice(0, 10), '90,000.00'),
    bankToBank(recent(1), '500.00', '12,345.00'),
  ];
  await call(ANN, 'POST', '/sync');
  const amounts = () => db.query<any>('select a.type, m.amount_minor::int as amount from public.account_amounts m join public.accounts a on a.id = m.account_id');
  assert.deepEqual(await amounts(), [{ type: 'bank', amount: 1234500 }]);
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual(await amounts(), [{ type: 'bank', amount: 1234500 }]);
});

test('an account is called what its bank calls itself, unless the person named it', async () => {
  await connect();
  await db.query(`update public.accounts set name = 'Bank-a card' where name = 'Card A'`);
  await db.query(`insert into public.accounts (user_id, name, type, tails, first_name) values ('${ANN}', 'Bank-a', 'bank', '{9999}', 'Bank-a 9999')`);
  fake.names = { 'noreply@bank-a.example': 'Sample Bank PLC.', 'app@bank-a.example': 'Sample Bank Mobile' };
  fake.mails = [purchase(), bankToBank(recent(2), '500.00', '9,500.00')];
  await call(ANN, 'POST', '/sync');
  const names = async () => (await db.query<{ name: string }>('select name from public.accounts order by name')).map((a) => a.name);
  assert.deepEqual(await names(), ['Bank A', 'Bank B', 'Bank-a', 'Sample Bank card']);

  // Emails saved before names were kept: one from each sender is opened again.
  await db.query("update public.accounts set name = 'Bank-a card' where name = 'Sample Bank card'");
  await db.query('update public.messages set sender_name = null');
  fake.fetched = [];
  await call(ANN, 'POST', '/sync');
  assert.equal(fake.fetched.length, 2);
  assert.deepEqual(await names(), ['Bank A', 'Bank B', 'Bank-a', 'Sample Bank card']);
  await call(ANN, 'POST', '/sync');
  assert.equal(fake.fetched.length, 2);
});

test('a shop keeps its category when its name gets better', async () => {
  await save(cardPurchase(recent(2), 'SAMPLE SHOP DHAKA BD', '300.00', recent(2).slice(0, 10), '48,500.00'));
  await db.query(`insert into public.categories (user_id, name) values ('${ANN}', 'Food')`);
  await db.query(`insert into public.shops (user_id, name, category_id) select user_id, 'SAMPLE SHOP DHAKA BD', id from public.categories where user_id = '${ANN}' and name = 'Food'`);
  await db.query(`update public.readings set reader_version = $1, result = jsonb_set(result, '{reading,party}', '"SAMPLE SHOP DHAKA BD"')`, [readerVersion - 1]);
  await call(ANN, 'POST', '/rebuild');
  assert.deepEqual(await db.query('select party from public.entries'), [{ party: 'SAMPLE SHOP' }]);
  assert.deepEqual(await db.query("select c.name from public.shops s join public.categories c on c.id = s.category_id where s.name = 'SAMPLE SHOP'"), [{ name: 'Food' }]);
});

const ride = (days: number, payment: string) => message('noreply@rides.example', recent(days),
  `Total: BDT 310.50\nYour payment\n${payment}: BDT 310.50\n1 Sample Road, Sample Town\nYou rode with SAMPLE DRIVER`);

test('a receipt paid in cash is asked about, and one paid by card is left to the bank', async () => {
  await connect();
  await db.query(`insert into public.accounts (user_id, name, type) values ('${ANN}', 'Cash', 'cash')`);
  fake.names = { 'noreply@rides.example': 'Sample Rides Receipts' };
  fake.mails = [ride(2, 'Cash'), ride(3, 'Visa ••••3333'), cardPurchase(recent(3), 'SAMPLE RIDES', '310.50', recent(3).slice(0, 10), '48,689.50')];
  await call(ANN, 'POST', '/sync');
  const entries = await db.query<any>('select a.name as account, e.party, e.amount_minor::int as amount from public.entries e join public.accounts a on a.id = e.from_account order by e.happened_at');
  assert.deepEqual(entries, [{ account: 'Card A', party: 'SAMPLE RIDES', amount: 31050 }, { account: 'Cash', party: 'Sample Rides', amount: 31050 }]);
  assert.deepEqual((await db.query<{ type: string }>('select type from public.questions')).map((q) => q.type), ['check_reading']);

  // The addresses and the driver's name are not kept.
  const [saved] = await db.query<{ body: string }>("select body from public.messages where sender = 'noreply@rides.example'");
  assert.equal(await env.seal.open(saved!.body, ANN), 'Total: BDT 310.50\nCash: BDT 310.50');
});

test('old receipts paid in cash are not asked about, and nobody without Cash gets a new account for one', async () => {
  await connect();
  fake.mails = [ride(20, 'Cash')];
  await call(ANN, 'POST', '/sync');
  assert.equal(await count('public.messages'), 0);
  fake.mails.push(ride(0, 'Cash'));
  await call(ANN, 'POST', '/sync');
  assert.deepEqual([await count('public.messages'), await count('public.entries'), await count('public.questions')], [1, 0, 0]);
});
