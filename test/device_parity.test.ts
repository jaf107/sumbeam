import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { test } from 'node:test';
import type { Db } from '../server/db.ts';
import { rebuild } from '../server/ledger.ts';
import { read, readerVersion } from '../server/reader.ts';
import { seal } from '../server/seal.ts';
import { ANN, database } from './database.ts';
import { bankToBank, bankToCard, cardPaid, cardPurchase, type Sample } from './samples.ts';

// The device rebuilds the same way as the server (`app/lib/local/rebuild_on_device.dart`). This test runs invented
// messages through the server and writes down what it saved. `app/test/local/parity_test.dart` runs the same steps on
// the device and must save the same. After changing the rebuild, run `UPDATE=1 node --test test/device_parity.test.ts`.
const FILE = new URL('../app/test/local/parity.json', import.meta.url);

const BANK = '10000000-0000-4000-8000-000000000001', SAVINGS = '10000000-0000-4000-8000-000000000002', CARD = '10000000-0000-4000-8000-000000000003';
const accounts = [
  { id: BANK, name: 'Bank A', type: 'bank', tails: ['1111'], created_at: '2026-12-01T00:00:01.000Z' },
  { id: SAVINGS, name: 'Bank B', type: 'bank', tails: ['2222'], created_at: '2026-12-01T00:00:02.000Z' },
  { id: CARD, name: 'Card A', type: 'card', tails: ['3333'], created_at: '2026-12-01T00:00:03.000Z' },
];
let n = 0;
const id = () => `20000000-0000-4000-8000-${String(++n).padStart(12, '0')}`;
const saved = (s: Sample, createdAt: string) => ({
  id: id(), external_id: `gmail-${n}`, channel: 'email', sender: s.sender, sender_name: null, received_at: s.receivedAt, created_at: createdAt,
  result: read(s.text, s.receivedAt),
});
const purchase = cardPurchase('2026-12-08T10:00:00.000Z', 'SAMPLE SHOP', '1,000', '08/12/26, 04:00:00 PM', '95,000');
const unknownCard = { ...purchase, text: purchase.text.replace('***3333', '***9999'), receivedAt: '2026-12-08T11:00:00.000Z' };
const first = [
  saved(purchase, '2026-12-08T10:00:05.000Z'),
  saved(bankToCard('2026-12-09T10:00:00.000Z', '5,000', '20,000'), '2026-12-09T10:00:05.000Z'),
  saved(cardPaid('2026-12-09T10:05:00.000Z', '5,000', '09/12/26', '100,000'), '2026-12-09T10:05:05.000Z'),
  saved(bankToBank('2026-12-10T10:00:00.000Z', '2,000', '18,000'), '2026-12-10T10:00:05.000Z'),
  saved(unknownCard, '2026-12-08T11:00:05.000Z'),
  saved(cardPurchase('2026-12-10T12:00:00.000Z', 'WEB SHOP', '10', '10/12/26, 06:00:00 PM', '93,800', 'USD'), '2026-12-10T12:00:05.000Z'),
  saved(cardPurchase('2026-12-10T13:00:00.000Z', 'SAMPLE CAFE GULSHAN', '200', '10/12/26, 07:00:00 PM', '93,600'), '2026-12-10T13:00:05.000Z'),
  saved(cardPurchase('2026-12-10T14:00:00.000Z', 'SAMPLE CAFE BANANI', '100', '10/12/26, 08:00:00 PM', '93,500'), '2026-12-10T14:00:05.000Z'),
];
const bill = {
  id: 'bill-1', sender: 'noreply@bank-a.example', receivedAt: '2026-12-11T11:00:00.000Z',
  text: 'Credit Card ending 3333 statement. Total Amount Due: BDT 4,800.00. Minimum Amount Due: BDT 500.00. Payment Due Date: 28/12/2026',
};
const typedId = id();
const steps = [
  {
    messages: first,
    // Typed before the bank's email about it came.
    typed: [{ id: typedId, kind: 'spend', from_account: CARD, amount_minor: 100000, happened_at: '2026-12-08T06:00:00.000Z', party: 'Lunch', created_at: '2026-12-08T09:00:00.000Z' }],
    corrections: [], deletions: [], answers: [],
  },
  {
    messages: [
      saved(cardPurchase('2026-12-11T10:00:00.000Z', 'OTHER SHOP', '300', '11/12/26, 04:00:00 PM', '92,500'), '2026-12-11T10:00:05.000Z'),
      saved(bill, '2026-12-11T11:00:05.000Z'),
    ],
    typed: [],
    corrections: [{ message: first[3]!.id, changed: ['note'], note: 'Rent' }],
    deletions: [{ message: first[5]!.id }],
    answers: [{ key: 'new_account:9999', answer: 'not_mine' }, { key: 'same_shop:SAMPLE CAFE BANANI|SAMPLE CAFE GULSHAN', answer: { chose: 'Same shop' } }],
  },
];

async function run(db: Db) {
  const keyOf = async (message: string) =>
    (await db.query<{ key: string }>('select e.key from public.entries e join public.entry_messages l on l.entry_id = e.id where l.message_id = $1', [message]))[0]!.key;
  const entryOf = async (message: string) => (await db.query<{ id: string }>('select id from public.entries where key = $1', [await keyOf(message)]))[0]!.id;
  for (const a of accounts) await db.query('insert into public.accounts (id, user_id, name, type, tails, created_at) values ($1, $2, $3, $4, $5, $6)', [a.id, ANN, a.name, a.type, a.tails, a.created_at]);
  for (const step of steps) {
    for (const m of step.messages) {
      await db.query('insert into public.messages (id, user_id, external_id, channel, sender, sender_name, received_at, created_at) values ($1, $2, $3, $4, $5, $6, $7, $8)', [m.id, ANN, m.external_id, m.channel, m.sender, m.sender_name, m.received_at, m.created_at]);
      await db.query('insert into public.readings (message_id, user_id, result, reader_version) values ($1, $2, $3, $4)', [m.id, ANN, JSON.stringify(m.result), readerVersion]);
    }
    for (const t of step.typed) {
      await db.query("insert into public.entries (id, user_id, source, kind, from_account, amount_minor, happened_at, party, created_at) values ($1, $2, 'manual', $3, $4, $5, $6, $7, $8)", [t.id, ANN, t.kind, t.from_account, t.amount_minor, t.happened_at, t.party, t.created_at]);
    }
    for (const c of step.corrections) await db.query('insert into public.corrections (entry_id, user_id, changed, note) values ($1, $2, $3, $4)', [await entryOf(c.message), ANN, c.changed, c.note]);
    for (const d of step.deletions) await db.query("insert into public.corrections (entry_id, user_id, deleted_at) values ($1, $2, '2026-12-11T00:00:00Z')", [await entryOf(d.message), ANN]);
    for (const a of step.answers) await db.query("update public.questions set answer = $2, answered_at = '2026-12-11T00:00:00Z' where key = $1", [a.key, JSON.stringify(a.answer)]);
    await rebuild(db, await seal(Buffer.alloc(32, 7).toString('base64')), ANN);
  }
  return await saved_(db);
}

/** What was saved, without the ids the database made up, so the device's can be compared. */
async function saved_(db: Db) {
  const iso = (at: unknown) => (at === null ? null : new Date(at as string).toISOString());
  const num = (value: unknown) => (value === null ? null : Number(value));
  const entries = await db.query<Record<string, unknown>>('select * from public.entries order by coalesce(key::text, id::text)');
  const ref = new Map(entries.map((e) => [e.id, e.key ?? e.id]));
  const corrections = await db.query<Record<string, unknown>>('select * from public.corrections');
  return {
    entries: entries.map((e) => ({ ref: ref.get(e.id), source: e.source, kind: e.kind, from: e.from_account, to: e.to_account, outside: e.outside_tail, amount: num(e.amount_minor), currency: e.currency, taka: num(e.taka_minor), rough: e.taka_is_rough, at: iso(e.happened_at), party: e.party, note: e.note })),
    links: (await db.query<Record<string, unknown>>('select * from public.entry_messages')).map((l) => ({ ref: ref.get(l.entry_id), message: l.message_id, tails: l.tails })).sort((a, b) => `${a.ref}${a.message}`.localeCompare(`${b.ref}${b.message}`)),
    balances: (await db.query<Record<string, unknown>>('select * from public.balances order by message_id')).map((b) => ({ account: b.account_id, amount: num(b.amount_minor), currency: b.currency, at: iso(b.confirmed_at), source: b.source, message: b.message_id })),
    bills: (await db.query<Record<string, unknown>>('select card_id, billed_on::text, due_on::text, amount_minor, minimum_minor, currency, message_id, came_by from public.card_bills order by card_id, billed_on')).map((b) => ({ card: b.card_id, billed: b.billed_on, due: b.due_on, amount: num(b.amount_minor), minimum: num(b.minimum_minor), currency: b.currency, message: b.message_id, by: b.came_by })),
    questions: (await db.query<Record<string, unknown>>('select * from public.questions order by key')).map((q) => ({ key: q.key, type: q.type, detail: q.detail, answer: q.answer })),
    corrections: corrections.map((c) => ({ ref: ref.get(c.entry_id), changed: [...(c.changed as string[])].sort(), party: c.party, note: c.note, kind: c.kind, deleted: c.deleted_at !== null })).sort((a, b) => `${a.ref}`.localeCompare(`${b.ref}`)),
    amounts: (await db.query<Record<string, unknown>>('select account_id, amount_minor, source from public.account_amounts order by account_id')).map((a) => ({ account: a.account_id, amount: num(a.amount_minor), source: a.source })),
  };
}

test('the device saves the same as the server for the same messages', async () => {
  const { db } = await database();
  const made = JSON.stringify({ accounts, person: ANN, readerVersion, steps, saved: await run(db) }, null, 1) + '\n';
  if (process.env.UPDATE) writeFileSync(FILE, made);
  assert.equal(readFileSync(FILE, 'utf8'), made, 'run UPDATE=1 node --test test/device_parity.test.ts');
});
