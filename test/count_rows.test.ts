import assert from 'node:assert/strict';
import { test } from 'node:test';
import { COUNTS_SQL, differences, readCounts } from '../dev/count_rows.ts';
import { ANN, database } from './database.ts';

test('the query counts every table, and two equal databases have no differences', async () => {
  const { db } = await database();
  await db.query(`insert into public.accounts (user_id, name, type) values ('${ANN}', 'Bank A', 'bank'), ('${ANN}', 'Cash', 'cash')`);
  const [row] = await db.query<{ counts: Record<string, number> }>(COUNTS_SQL);
  const counts = row!.counts;
  assert.equal(counts.accounts, 2);
  assert.equal(counts.entries, 0);
  assert.ok('locked_changes' in counts && 'messages' in counts);
  assert.deepEqual(differences(counts, readCounts(JSON.stringify(counts))), []);
});

test('a missing or different count is named, also from an answer that wraps the JSON', () => {
  const wrapped = '[{"counts": "{\\"accounts\\": 2, \\"entries\\": 5}"}]';
  assert.deepEqual(readCounts(wrapped), { accounts: 2, entries: 5 });
  assert.deepEqual(differences({ accounts: 2, entries: 5 }, { accounts: 2, entries: 4, shops: 1 }),
    ['entries: 5 and 4', 'shops: missing and 1']);
  assert.throws(() => readCounts('nothing'));
});
