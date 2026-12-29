import assert from 'node:assert/strict';
import { test } from 'node:test';
import { syncUser } from '../server/sync.ts';
import { google } from '../server/google.ts';
import { rebuild } from '../server/ledger.ts';
import { readerVersion } from '../server/reader.ts';
import { seal } from '../server/seal.ts';
import { whyMessage } from '../server/why.ts';
import { ANN, BEN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';
import { cardPurchase } from './samples.ts';

const ago = (days: number) => new Date(Date.now() - days * 86_400_000).toISOString();

/** Ann's Gmail with one purchase of so many days ago, read. */
async function withPurchase(days: number) {
  const { db } = await database();
  const lock = await seal(Buffer.alloc(32, 7).toString('base64'));
  const fake = new FakeGoogle();
  fake.mails = [cardPurchase(ago(days), 'SAMPLE SHOP', '1,200.00', ago(days).slice(0, 10), '48,800.00')];
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card A', 'card', '{3333}')`);
  await db.query(`insert into public.gmail_connections (user_id, email, token_secret_id, read_from)
    values ('${ANN}', 'ann@example.com', vault.create_secret('refresh'), now() - interval '1 year')`);
  const gmail = google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example', fetch: fake.fetch });
  await syncUser(db, gmail, lock, ANN);
  const [{ id }] = await db.query<{ id: string }>('select id from public.messages') as [{ id: string }];
  return { db, lock, id, fake, gmail };
}
const words = (why?: { pieces: { what: string; words: string }[] }) => why?.pieces.map((p) => `${p.what}: ${p.words}`);
const used = ['kind: transaction was made', 'shop: SAMPLE SHOP', 'amount: 1,200.00', `date: ${ago(3).slice(0, 10)}`, 'balance: 48,800.00', 'card: Card', 'account: **3333'];

test('an email shows what was used of it, and where that stands', async () => {
  const { db, lock, id, gmail } = await withPurchase(3);
  const why = (await whyMessage(db, lock, gmail, ANN, id))!;
  assert.deepEqual([why.channel, why.sender, why.deletedAt], ['email', 'noreply@bank-a.example', null]);
  assert.deepEqual(words(why), used);
  assert.equal(why.pieces[0]!.says, 'spend');
  assert.equal(why.gmailLink, null, 'the text is there, so Gmail adds nothing');
  for (const piece of why.pieces) assert.equal(why.text!.slice(piece.start, piece.end), piece.words);
  assert.equal(await whyMessage(db, lock, gmail, BEN, id), undefined);
  assert.equal(await whyMessage(db, lock, gmail, ANN, 'no-id'), undefined);
});

test('after 90 days only the pieces are left, and they can’t be read in the database', async () => {
  const { db, lock, id, gmail } = await withPurchase(3);
  await db.query("update public.messages set received_at = received_at - interval '90 days', created_at = created_at - interval '90 days'");
  await db.query('select private.clean_up()');
  const why = (await whyMessage(db, lock, gmail, ANN, id))!;
  assert.equal(why.text, null);
  assert.ok(Math.abs(Date.parse(why.deletedAt!) - Date.parse(ago(3))) < 60_000);
  assert.deepEqual(words(why), used);
  assert.equal(why.pieces[0]!.start, undefined);
  const [row] = await db.query<{ pieces: string }>('select pieces from public.readings');
  assert.doesNotMatch(Buffer.from(row!.pieces, 'base64').toString('latin1'), /SAMPLE|1,200/);
});

test('an email that was old already when it was read says that its text was never saved', async () => {
  const { db, lock, id, gmail } = await withPurchase(200);
  const why = (await whyMessage(db, lock, gmail, ANN, id))!;
  assert.deepEqual([why.text, why.deletedAt], [null, null]);
  assert.equal(why.pieces.length, used.length);
});

test('an email without its text opens in Gmail by its Message-ID, in the account it came to', async () => {
  const { db, lock, id, fake, gmail } = await withPurchase(200);
  const [{ external_id }] = await db.query<{ external_id: string }>('select external_id from public.messages') as [{ external_id: string }];
  const why = (await whyMessage(db, lock, gmail, ANN, id))!;
  assert.equal(why.gmailLink, `https://mail.google.com/mail/?authuser=ann%40example.com#search/rfc822msgid:${external_id}%40mail.example`);
  assert.equal((await db.query("select 1 from public.messages where body is not null")).length, 0, 'nothing of it is saved');

  fake.broken = true;
  assert.equal((await whyMessage(db, lock, gmail, ANN, id))!.gmailLink, null, 'no link when Gmail fails');
  fake.broken = false;
  await db.query('delete from public.gmail_connections');
  assert.equal((await whyMessage(db, lock, gmail, ANN, id))!.gmailLink, null, 'no link without Gmail');
});

test('messages saved before this get their pieces when they are read again', async () => {
  const { db, lock, id, gmail } = await withPurchase(3);
  await db.query('update public.readings set pieces = null, reader_version = $1', [readerVersion - 1]);
  await rebuild(db, lock, ANN);
  await db.query('update public.messages set body = null');
  assert.deepEqual(words(await whyMessage(db, lock, gmail, ANN, id)), used);
});
