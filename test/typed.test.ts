import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { rebuild } from '../server/ledger.ts';
import { read, readerVersion } from '../server/reader.ts';
import { seal } from '../server/seal.ts';
import { ANN, database } from './database.ts';
import { cardPurchase, message, type Sample } from './samples.ts';

const lock = await seal(Buffer.alloc(32, 7).toString('base64'));
const id = (n: number) => `00000000-0000-4000-8000-0000000000${n}`;
const [CARD, BANK] = [id(11), id(12)];
let db: Db;

const arrives = async (sample: Sample, savedAt = 'now()') => {
  await db.query(`with m as (insert into public.messages (user_id, channel, sender, external_id, received_at, created_at) values ($1, 'email', $2, $3, $4, ${savedAt}) returning id)
    insert into public.readings (message_id, user_id, result, reader_version) select id, $1, $5::text::jsonb, $6 from m`,
  [ANN, sample.sender, sample.id, sample.receivedAt, JSON.stringify(read(sample.text, sample.receivedAt)), readerVersion]);
  await rebuild(db, lock, ANN);
};
const type = async (n: number, row: { amount: number; day?: string; from?: string; to?: string; kind?: string; name?: string; note?: string; category?: string }) => {
  await db.query(`insert into public.entries (id, user_id, kind, from_account, to_account, amount_minor, happened_at, party, note, source, created_at)
    values ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'manual', now() - interval '1 hour')`,
  [id(n), ANN, row.kind ?? 'spend', row.from ?? null, row.to ?? null, row.amount, `${row.day ?? '2026-12-10'}T06:00:00Z`, row.name ?? null, row.note ?? null]);
  if (row.category) {
    await db.query('insert into public.categories (user_id, name) values ($1, $2) on conflict do nothing', [ANN, row.category]);
    await db.query('insert into public.entry_categories (user_id, entry_id, category_id, amount_minor) select $1, $2, id, $3 from public.categories where user_id = $1 and name = $4', [ANN, id(n), row.amount, row.category]);
  }
};
const purchase = (amount = '500.00', day = '2026-12-10') => cardPurchase(`${day}T14:00:00Z`, 'SAMPLE SHOP', amount, `${day} 20:00:00`, '9,000.00');
const shown = () => db.query<any>(`select e.source, e.kind, e.from_account, e.to_account, e.amount_minor::int as amount, e.party, e.note,
  (select c.name from public.entry_categories ec join public.categories c on c.id = ec.category_id where ec.entry_id = e.id) as category
  from public.shown_entries e where e.deleted_at is null order by e.source, e.happened_at`);

beforeEach(async () => {
  ({ db } = await database());
  await db.query(`insert into public.accounts (id, user_id, name, type, tails) values ('${CARD}', '${ANN}', 'Card', 'card', '{3333}'), ('${BANK}', '${ANN}', 'Bank', 'bank', '{1111}')`);
});

test('a typed entry and its later message become one, with what the person wrote', async () => {
  await type(21, { amount: 50000, from: CARD, name: 'Birthday cake', note: 'For Mum', category: 'Gifts' });
  await arrives(purchase());
  const one = { source: 'message', kind: 'spend', from_account: CARD, to_account: null, amount: 50000, party: 'Birthday cake', note: 'For Mum', category: 'Gifts' };
  assert.deepEqual(await shown(), [one]);
  // It stays that way when everything is worked out again.
  await rebuild(db, lock, ANN);
  assert.deepEqual(await shown(), [one]);
});

test('a name that only repeats the category gives way to the shop', async () => {
  await type(21, { amount: 50000, from: CARD, name: 'Food', category: 'Food' });
  await arrives(purchase());
  const [entry] = await shown();
  assert.deepEqual([entry.party, entry.category], ['SAMPLE SHOP', 'Food']);
});

test('another amount, account or day stays apart', async () => {
  await type(21, { amount: 50100, from: CARD });
  await type(22, { amount: 50000, from: BANK });
  await type(23, { amount: 50000, from: CARD, day: '2026-12-08' });
  await type(24, { amount: 50000, to: CARD, kind: 'money_in' });
  await arrives(purchase());
  assert.equal((await shown()).length, 5);
});

test('one message takes in one entry, and one typed after the message is a second payment', async () => {
  await type(21, { amount: 50000, from: CARD, name: 'First' });
  await type(22, { amount: 50000, from: CARD, name: 'Second' });
  await arrives(purchase());
  assert.deepEqual((await shown()).map((e) => e.party).sort(), ['First', 'Second']);
  await arrives(purchase('700.00'), "now() - interval '2 hours'");
  await type(23, { amount: 70000, from: CARD });
  await rebuild(db, lock, ANN);
  assert.equal((await shown()).filter((e) => e.amount === 70000).length, 2);
});

test('a move typed with both accounts joins a message that knows only one', async () => {
  await type(21, { amount: 25000, from: BANK, to: CARD, kind: 'card_payment', name: 'Card bill' });
  await arrives(message('app@bank-a.example', '2026-12-10T14:00:00Z',
    'Dear Customer,\n\nYour A/C: 1**1111 has been debited by Tk 250.00 for EFT Instruction to A/C: 0**9999. Your A/C balance is Tk. 7,000.00.'));
  assert.deepEqual((await shown()).map((e) => [e.source, e.kind, e.from_account, e.to_account]), [['message', 'card_payment', BANK, CARD]]);
});

test('a typed entry the person deleted joins nothing', async () => {
  await type(21, { amount: 50000, from: CARD, name: 'Typed' });
  await db.query('insert into public.corrections (entry_id, user_id, deleted_at) values ($1, $2, now())', [id(21), ANN]);
  await arrives(purchase());
  assert.deepEqual((await shown()).map((e) => e.party), ['SAMPLE SHOP']);
});
