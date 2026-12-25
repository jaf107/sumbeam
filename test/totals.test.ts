import assert from 'node:assert/strict';
import { test } from 'node:test';
import { match } from '../src/match.ts';
import { costs } from '../src/totals.ts';
import { accounts, alert, cardPurchase } from './samples.ts';

const dinner = cardPurchase('2026-12-12T11:18:32Z', 'SAMPLE GRILL', '900', '12/12/26, 05:18:30 PM', '99,100');
const back = (amount: string, note: string, day = '12') =>
  alert(`2026-12-${day}T12:25:48Z`, 'TRANSFER', amount, 'Credit', `${day}/12/2026`, `APP : ${note};10000009 / TrnUniqueId:AB202612120000000000`);

test('a friend paying back a share is asked about, then lowers that purchase', () => {
  const { entries, questions } = match([dinner, back('450.00', 'grill')], accounts);
  assert.deepEqual(questions, [{ type: 'possible_payback', entry: entries[1]!.id, purchases: [entries[0]!.id] }]);
  assert.equal(costs(entries).get(entries[0]!.id)!.minor, 90000);
  assert.equal(costs(entries, { paybacks: [{ entry: entries[1]!.id, purchases: [entries[0]!.id] }] }).get(entries[0]!.id)!.minor, 45000);
});

test('money back larger than the purchase, too late or unrelated is not a payback', () => {
  for (const m of [back('5,000.00', 'grill'), back('450.00', 'grill', '22'), back('450.00', 'rent')]) {
    assert.deepEqual(match([dinner, m], accounts).questions, []);
  }
});

test('money back never makes a purchase cost less than nothing', () => {
  const { entries } = match([dinner, back('900.00', 'grill')], accounts);
  const both = { entry: entries[1]!.id, purchases: [entries[0]!.id] };
  assert.equal(costs(entries, { paybacks: [both, both] }).get(entries[0]!.id)!.minor, 0);
});
