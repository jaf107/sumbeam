import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { nameFor } from '../server/names.ts';
import { ANN, BEN, database } from './database.ts';

let db: Db;
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [BANK, CARD, CASH] = [id(11), id(12), id(13)];

async function amounts() {
  const rows = await db.query<{ account_id: string; amount: number }>('select account_id, amount_minor::int as amount from public.account_amounts');
  return Object.fromEntries(rows.map((r) => [r.account_id, r.amount]));
}
const balance = (account: string, amount: number, at: string, source = 'typed') =>
  db.query(`insert into public.balances (user_id, account_id, amount_minor, confirmed_at, source) values ('${ANN}', $1, $2, $3, $4)`, [account, amount, at, source]);
async function entry(kind: string, from: string | null, to: string | null, amount: number, at: string, more = '') {
  const [row] = await db.query<{ id: string }>(
    `insert into public.entries (user_id, kind, from_account, to_account, amount_minor, happened_at${more && ', source, created_at'})
     values ('${ANN}', $1, $2, $3, $4, $5${more}) returning id`, [kind, from, to, amount, at]);
  return row!.id;
}

beforeEach(async () => {
  ({ db } = await database());
  await db.query(`insert into public.accounts (id, user_id, name, type) values
    ('${BANK}', '${ANN}', 'Bank', 'bank'), ('${CARD}', '${ANN}', 'Card', 'card'), ('${CASH}', '${ANN}', 'Cash', 'cash')`);
});

test('an amount follows the entries after it, and not the ones before', async () => {
  await balance(BANK, 100000, '2026-12-10T10:00:00Z');
  await entry('spend', BANK, null, 999, '2026-12-09T10:00:00Z');
  await entry('spend', BANK, null, 5000, '2026-12-11T10:00:00Z');
  await entry('money_in', null, BANK, 20000, '2026-12-12T10:00:00Z');
  assert.deepEqual(await amounts(), { [BANK]: 115000 });
});

test('for a card it is what is owed: buying adds to it and paying the bill takes it away', async () => {
  await balance(CARD, 30000, '2026-12-10T10:00:00Z');
  await balance(BANK, 100000, '2026-12-10T10:00:00Z');
  await entry('spend', CARD, null, 7000, '2026-12-11T10:00:00Z');
  await entry('card_payment', BANK, CARD, 30000, '2026-12-12T10:00:00Z');
  assert.deepEqual(await amounts(), { [CARD]: 7000, [BANK]: 70000 });
});

test('the newest confirmed amount wins, and one typed over a message is marked', async () => {
  await balance(BANK, 100000, '2026-12-10T10:00:00Z', 'message');
  await balance(BANK, 90000, '2026-12-11T10:00:00Z');
  const [row] = await db.query<any>('select amount_minor::int as amount, was_corrected from public.account_amounts');
  assert.deepEqual(row, { amount: 90000, was_corrected: true });
});

test('a payment remembered after counting still changes the amount, even with an older date', async () => {
  await balance(CASH, 50000, '2026-12-10T10:00:00Z');
  await entry('spend', CASH, null, 4000, '2026-12-08T00:00:00Z', ", 'manual', '2026-12-10T11:00:00Z'");
  assert.deepEqual(await amounts(), { [CASH]: 46000 });
});

test('a merged account counts on the one it went into, but what was owed on a card never does', async () => {
  const other = id(14);
  await db.query(`insert into public.accounts (id, user_id, name, type) values ('${other}', '${ANN}', 'Bank again', 'bank')`);
  await balance(BANK, 100000, '2026-12-10T10:00:00Z');
  await balance(CARD, 30000, '2026-12-12T10:00:00Z');
  await entry('spend', other, null, 5000, '2026-12-11T10:00:00Z');
  await entry('spend', CARD, null, 1000, '2026-12-11T10:00:00Z');
  await entry('transfer', BANK, other, 700, '2026-12-11T10:00:00Z');
  await db.query(`update public.accounts set status = 'merged', merged_into = '${other}' where id = '${CARD}'`);
  await db.query(`update public.accounts set status = 'merged', merged_into = '${BANK}' where id = '${other}'`);
  assert.deepEqual(await amounts(), { [BANK]: 94000 });
  await assert.rejects(db.query(`update public.accounts set merged_into = null where id = '${CARD}'`));
});

test('a deleted entry no longer counts, and a corrected one counts as corrected', async () => {
  await balance(BANK, 100000, '2026-12-10T10:00:00Z');
  const gone = await entry('spend', BANK, null, 5000, '2026-12-11T10:00:00Z');
  const changed = await entry('spend', BANK, null, 5000, '2026-12-11T10:00:00Z');
  await db.query(`insert into public.corrections (entry_id, user_id, deleted_at) values ($1, '${ANN}', now())`, [gone]);
  await db.query(`insert into public.corrections (entry_id, user_id, changed, amount_minor) values ($1, '${ANN}', '{amount_minor}', 6000)`, [changed]);
  assert.deepEqual(await amounts(), { [BANK]: 94000 });
});

test('foreign money without its taka amount is left out instead of guessed', async () => {
  await balance(CARD, 0, '2026-12-10T10:00:00Z');
  await db.query(`insert into public.entries (user_id, kind, from_account, amount_minor, currency, taka_minor, happened_at) values
    ('${ANN}', 'spend', '${CARD}', 2000, 'USD', null, '2026-12-11T10:00:00Z'), ('${ANN}', 'spend', '${CARD}', 1000, 'USD', 122000, '2026-12-11T10:00:00Z')`);
  assert.deepEqual(await amounts(), { [CARD]: 122000 });
});

test('nobody sees another person’s amounts', async () => {
  await balance(BANK, 100000, '2026-12-10T10:00:00Z');
  const seen = async (who: string) => await db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [who]);
    await tx.query('set local role authenticated');
    return (await tx.query('select 1 from public.account_amounts')).length;
  });
  assert.equal(await seen(ANN), 1);
  assert.equal(await seen(BEN), 0);
});

test('an entry the amount already includes changes nothing', async () => {
  await balance(CASH, 50000, '2026-12-10T10:00:00Z');
  const added = await entry('spend', CASH, null, 4000, '2026-12-11T00:00:00Z');
  await db.query('update public.entries set already_counted = true where id = $1', [added]);
  assert.deepEqual(await amounts(), { [CASH]: 50000 });
});

test('a first name for a new account comes from who writes about it', () => {
  assert.equal(nameFor('alerts@samplebank.com.bd', false), 'Samplebank');
  assert.equal(nameFor('no-reply@mail.abc.com', true), 'ABC card');
  assert.equal(nameFor('SamplePay', false), 'SamplePay');
  assert.equal(nameFor('', false), 'New account');
  assert.equal(nameFor('alerts@samplebank.com.bd', true, new Map([['samplebank.com.bd', 'Sample Bank']])), 'Sample Bank card');
});
