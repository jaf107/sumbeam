import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { rebuild } from '../server/ledger.ts';
import { read, readerVersion } from '../server/reader.ts';
import { seal } from '../server/seal.ts';
import { ANN, database } from './database.ts';

const lock = await seal(Buffer.alloc(32, 7).toString('base64'));
const CARD = '00000000-0000-4000-8000-000000000011';
let db: Db;
let n = 0;

const billArrives = async (total: string, receivedAt = '2026-12-10T04:00:00Z') => {
  const text = `Credit Card ending 3333. Total Amount Due: BDT ${total}. Minimum Amount Due: BDT 500.00. Payment Due Date: 28/12/2026`;
  await db.query(`with m as (insert into public.messages (user_id, channel, sender, external_id, received_at) values ($1, 'email', 'bills@bank-a.example', $2, $3) returning id)
    insert into public.readings (message_id, user_id, result, reader_version) select id, $1, $4::text::jsonb, $5 from m`,
  [ANN, `bill-${++n}`, receivedAt, JSON.stringify(read(text, receivedAt)), readerVersion]);
  await rebuild(db, lock, ANN);
};
const bills = () => db.query<{ billed_on: string; due_on: string | null; amount: number; came_by: string }>(
  'select billed_on::text, due_on::text, amount_minor::int as amount, came_by from public.card_bills order by billed_on');

beforeEach(async () => {
  ({ db } = await database());
  await db.query(`insert into public.accounts (id, user_id, name, type, tails) values ('${CARD}', '${ANN}', 'Card', 'card', '{3333}')`);
});

test('a card bill email fills in the bill, and a newer email about the same bill corrects it', async () => {
  await billArrives('4,000.00');
  assert.deepEqual(await bills(), [{ billed_on: '2026-12-10', due_on: '2026-12-28', amount: 400000, came_by: 'email' }]);
  await billArrives('4,100.00', '2026-12-10T05:00:00Z');
  assert.deepEqual((await bills()).map((b) => b.amount), [410000]);
});

test('a bill the person typed or skipped is never changed by the email', async () => {
  await db.query("insert into public.card_bills (user_id, card_id, billed_on, amount_minor, came_by) values ($1, $2, '2026-12-08', 390000, 'person')", [ANN, CARD]);
  await billArrives('4,000.00');
  assert.deepEqual((await bills()).map((b) => [b.amount, b.came_by]), [[390000, 'person']]);

  await db.query('delete from public.card_bills');
  await db.query("insert into public.card_bills (user_id, card_id, billed_on, amount_minor, came_by, skipped) values ($1, $2, '2026-12-10', 1, 'email', true)", [ANN, CARD]);
  await billArrives('4,000.00', '2026-12-10T06:00:00Z');
  assert.deepEqual((await bills()).map((b) => b.amount), [1]);
});

test('a bill without a due day is asked about once for the card, and the picked day survives a rebuild', async () => {
  const noDay = async (receivedAt: string) => {
    const text = 'Credit Card ending 3333. Total Amount Due: BDT 4,000.00.';
    await db.query(`with m as (insert into public.messages (user_id, channel, sender, external_id, received_at) values ($1, 'email', 'bills@bank-a.example', $2, $3) returning id)
      insert into public.readings (message_id, user_id, result, reader_version) select id, $1, $4::text::jsonb, $5 from m`,
    [ANN, `bill-${++n}`, receivedAt, JSON.stringify(read(text, receivedAt)), readerVersion]);
    await rebuild(db, lock, ANN);
  };
  const asked = () => db.query<{ key: string; answer: unknown }>("select key, answer from public.questions where type = 'bill_due'");
  await noDay('2026-11-10T04:00:00Z');
  assert.deepEqual(await asked(), [{ key: `bill_due:${CARD}`, answer: null }]);

  // What the app saves when the person picks the 28th.
  await db.query("update public.card_bills set due_on = '2026-11-28', came_by = 'person'");
  await db.query(`update public.questions set answer = '{"name":"Pick the day"}', answered_at = now() where type = 'bill_due'`);
  await rebuild(db, lock, ANN);
  assert.deepEqual((await bills()).map((b) => [b.due_on, b.came_by]), [['2026-11-28', 'person']]);

  await noDay('2026-12-10T04:00:00Z');
  assert.deepEqual((await asked()).map((q) => q.answer), [{ name: 'Pick the day' }]);
  assert.deepEqual((await bills()).map((b) => b.due_on), ['2026-11-28', null]);
});
