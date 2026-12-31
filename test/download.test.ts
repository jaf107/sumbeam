import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { DOWNLOADED, download } from '../server/download.ts';
import { google } from '../server/google.ts';
import { seal } from '../server/seal.ts';
import { syncUser } from '../server/sync.ts';
import { ANN, BEN, database } from './database.ts';
import { FakeGoogle } from './fake_google.ts';
import { cardPurchase } from './samples.ts';

test('every table the device keeps is downloaded, except the ones that stay where they are', () => {
  const dart = readFileSync(new URL('../app/lib/local/columns.dart', import.meta.url), 'utf8');
  const kept = [...dart.matchAll(/^  '([a-z_]+)': \{/gm)].map((m) => m[1]);
  const staysHere = ['devices', 'gmail_states', 'gmail_connections', 'sms_keys', 'card_statements', 'rates']; // as `app/lib/sync/merge.dart`
  assert.deepEqual([...DOWNLOADED, ...staysHere].sort(), kept.sort());
});

test('a person downloads their own rows, with the message text opened', async () => {
  const { db } = await database();
  const lock = await seal(Buffer.alloc(32, 7).toString('base64'));
  const day = new Date(Date.now() - 3 * 86_400_000).toISOString();
  const fake = new FakeGoogle();
  fake.mails = [cardPurchase(day, 'SAMPLE SHOP', '1,200.00', day.slice(0, 10), '48,800.00')];
  await db.query(`insert into public.accounts (user_id, name, type, tails) values ('${ANN}', 'Card A', 'card', '{3333}')`);
  await db.query(`insert into public.gmail_connections (user_id, email, token_secret_id, read_from)
    values ('${ANN}', 'ann@example.com', vault.create_secret('refresh'), now() - interval '1 year')`);
  await syncUser(db, google({ clientId: 'id', clientSecret: 'secret', redirectUri: 'https://x.example', fetch: fake.fetch }), lock, ANN);

  const { tables, unreadable } = await download(db, lock, ANN);
  assert.equal(unreadable, 0);
  assert.equal(tables.accounts!.length, 1);
  assert.equal(tables.entries!.length, 1);
  assert.equal(tables.entries![0]!.amount_minor, 120000); // a number, not text
  assert.equal(tables.messages![0]!.body, fake.mails[0]!.text);
  assert.ok(JSON.parse(tables.readings![0]!.pieces as string).length > 0);
  assert.equal(tables.entry_messages![0]!.message_id, tables.messages![0]!.id);

  const ben = await download(db, lock, BEN);
  assert.ok(Object.values(ben.tables).every((rows) => rows.length === 0));

  // A text locked with another key arrives empty and is counted, so the move can stop.
  const other = await seal(Buffer.alloc(32, 8).toString('base64'));
  assert.equal((await download(db, other, ANN)).unreadable, 2);
});
