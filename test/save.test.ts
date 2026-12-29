import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { ANN, BEN, database } from './database.ts';

let db: Db;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [BANK, ENTRY] = [id(11), id(21)];
const entry = { id: ENTRY, kind: 'spend', from_account: BANK, amount_minor: 5000, happened_at: '2026-12-10T10:00:00Z', source: 'manual' };

type Change = { do: string; table: string; row: Record<string, unknown> };
const save = (changes: Change[], who = ANN) => db.transaction(async (tx) => {
  await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [who]);
  await tx.query('set local role authenticated');
  await tx.query('select public.save_changes($1::text::jsonb)', [JSON.stringify(changes)]);
});
const add = (table: string, row: Record<string, unknown>): Change => ({ do: 'add', table, row });
const put = (table: string, row: Record<string, unknown>): Change => ({ do: 'put', table, row });
const all = (table: string) => db.query<any>(`select * from public.${table}`);

beforeEach(async () => {
  ({ db } = await database());
  await save([add('accounts', { id: BANK, name: 'Bank', type: 'bank' })]);
});

test('new rows belong to whoever is signed in, whatever the change says', async () => {
  await save([add('entries', { ...entry, user_id: BEN })]);
  assert.equal((await all('entries'))[0].user_id, ANN);
});

test('sending the same changes twice changes nothing', async () => {
  const changes = [add('entries', entry), put('entry_categories', { entry_id: ENTRY, category: 'Food', amount_minor: 5000 })];
  await save(changes);
  await save(changes);
  for (const table of ['entries', 'entry_categories', 'categories']) assert.equal((await all(table)).length, 1, table);
});

test('when one change fails, none of them is saved', async () => {
  await assert.rejects(save([add('entries', entry), add('entries', { ...entry, id: id(22), amount_minor: -1 })]));
  assert.equal((await all('entries')).length, 0);
});

test('a second correction keeps the first', async () => {
  await save([add('entries', entry), put('corrections', { entry_id: ENTRY, changed: ['note'], note: 'Lunch' })]);
  await save([put('corrections', { entry_id: ENTRY, changed: ['amount_minor'], amount_minor: 6000 })]);
  const [shown] = await all('shown_entries');
  assert.equal(shown.note, 'Lunch');
  assert.equal(Number(shown.amount_minor), 6000);
});

test('a category is used by name, and can be taken away again', async () => {
  await save([add('entries', entry), put('entry_categories', { entry_id: ENTRY, category: 'Pets', amount_minor: 5000 })]);
  await save([put('entry_categories', { entry_id: ENTRY, category: 'Food', amount_minor: 5000 })]);
  const rows = await db.query<any>('select c.name from public.entry_categories e join public.categories c on c.id = e.category_id');
  assert.deepEqual(rows, [{ name: 'Food' }]);
  await save([{ do: 'delete', table: 'entry_categories', row: { entry_id: ENTRY } }, put('shops', { name: 'SHOP', category: null })]);
  assert.equal((await all('entry_categories')).length, 0);
  assert.equal((await all('shops'))[0].category_id, null);
});

test('settings are one row for each person', async () => {
  await save([put('settings', { theme: 'bold' })]);
  await save([put('settings', { sms: 'working' })]);
  const rows = await all('settings');
  assert.equal(rows.length, 1);
  assert.deepEqual([rows[0].theme, rows[0].sms], ['bold', 'working']);
});

test('nobody can change, delete or point at another person’s rows', async () => {
  await save([add('entries', entry), put('settings', { theme: 'bold' })]);
  // The app never deletes an account row, so nobody may, the owner neither (`20261229170000_no_needless_deletes.sql`).
  for (const who of [BEN, ANN]) await assert.rejects(save([{ do: 'delete', table: 'accounts', row: { id: BANK } }], who), /permission denied/);
  await assert.rejects(save([put('accounts', { id: BANK, name: 'Taken', type: 'bank' })], BEN));
  await assert.rejects(save([add('entries', { ...entry, id: id(23) })], BEN));
  await assert.rejects(save([put('corrections', { entry_id: ENTRY, changed: ['note'], note: 'x' })], BEN));
  assert.equal((await all('accounts'))[0].name, 'Bank');
  assert.equal((await all('corrections')).length, 0);
});

test('what only the server may write stays closed', async () => {
  const message = { id: id(31), channel: 'sms', sender: 'x', external_id: 'x', received_at: '2026-12-10T10:00:00Z' };
  await assert.rejects(save([add('messages', message)]), /unknown table/);
  await assert.rejects(save([add('sms_keys', { fingerprint: 'x' })]), /unknown table/);
  await assert.rejects(save([add('entries', { ...entry, source: 'message' })]));
  await assert.rejects(save([add('balances', { id: id(32), account_id: BANK, amount_minor: 1, confirmed_at: '2026-12-10T10:00:00Z', source: 'message' })]));
  await assert.rejects(save([add('questions', { id: id(33), type: 'x', key: 'x', detail: {} })]));
  await assert.rejects(save([put('questions', { id: id(33), key: 'x' })]));
  await assert.rejects(save([add('accounts; drop table public.entries', { id: id(34) })]), /unknown table/);
  await assert.rejects(save([add('accounts', { 'id) select 1; --': 1 })]), /nothing to change/);
});

test('a typed amount can be taken back, but not what a message said or another person’s', async () => {
  await save([add('accounts', { id: id(12), name: 'Bank', type: 'bank' })], BEN);
  for (const [who, source] of [[ANN, 'typed'], [ANN, 'message'], [BEN, 'typed']]) {
    await db.query(`insert into public.balances (user_id, account_id, amount_minor, confirmed_at, source)
      select user_id, id, 100, now(), $2 from public.accounts where user_id = $1 limit 1`, [who, source]);
  }
  const left = async () => (await db.query<any>('select user_id, source from public.balances order by user_id, source'));
  assert.equal((await left()).length, 3);
  for (const source of ['typed', 'message']) await save([{ do: 'delete', table: 'balances', row: { source } }]);
  assert.deepEqual(await left(), [{ user_id: ANN, source: 'message' }, { user_id: BEN, source: 'typed' }]);
});

test('someone who isn’t signed in can’t use it at all', async () => {
  await assert.rejects(db.transaction(async (tx) => {
    await tx.query('set local role anon');
    await tx.query("select public.save_changes('[]')");
  }), /permission denied/);
});
