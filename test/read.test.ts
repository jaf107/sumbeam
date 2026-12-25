import assert from 'node:assert/strict';
import { test } from 'node:test';
import { findDate, read, toMinor } from '../src/read.ts';
import type { Reading } from '../src/types.ts';
import * as s from './samples.ts';

const at = '2026-12-10T10:00:00Z';
const ok = (text: string, receivedAt = at): Reading => {
  const result = read({ text, receivedAt });
  assert.equal(result.status, 'read', JSON.stringify(result));
  return (result as { reading: Reading }).reading;
};
const ignored = (text: string) => {
  const result = read({ text, receivedAt: at });
  return result.status === 'ignored' ? result.why : result.status;
};

test('amounts keep every poisha and accept lakh commas', () => {
  assert.equal(toMinor('1,52,215.52'), 15221552);
  assert.equal(toMinor('1,00000.00'), 10000000);
  assert.equal(toMinor('430.4'), 43040);
  assert.equal(toMinor('80'), 8000);
});

test('the date order closest to the arrival time wins', () => {
  assert.equal(findDate('on 03/12/26, 04:08:53 PM', '2026-12-03T10:08:55Z'), '2026-12-03T10:08:53.000Z');
  assert.equal(findDate('12/3/2026 4:08:53 PM', '2026-12-03T10:08:55Z'), '2026-12-03T10:08:53.000Z');
  assert.equal(findDate('26-12-03 16:08:53', '2026-12-03T10:08:55Z'), '2026-12-03T10:08:53.000Z');
  assert.equal(findDate('20-Dec-26 12:11:49 AM', '2026-12-19T18:12:00Z'), '2026-12-19T18:11:49.000Z');
});

test('card purchase in a table', () => {
  const r = ok(s.cardPurchase(at, 'SAMPLE CAFE', '1,380', '10/12/26, 04:00:00 PM', '98,620.50').text);
  assert.deepEqual([r.kind, r.amount.minor, r.balance?.minor, r.fromTail, r.party], ['spend', 138000, 9862050, '3333', 'SAMPLE CAFE']);
});

test('foreign purchase keeps its currency while the balance stays in taka', () => {
  const r = ok(s.cardPurchase(at, 'SOFTWARE CO', '20', '10/12/26, 04:00:00 PM', '98,620.50', 'USD').text);
  assert.deepEqual([r.amount, r.balance], [{ minor: 2000, currency: 'USD' }, { minor: 9862050, currency: 'BDT' }]);
});

test('a card bill payment is never spending', () => {
  assert.equal(ok(s.cardPaid(at, '4,000', '2026-12-10 04:00:00 PM', '99,000').text).kind, 'card_payment');
  const out = ok(s.bankToCard(at, '4,000.00', '60,000.00').text);
  assert.deepEqual([out.kind, out.direction, out.fromTail, out.toTail], ['card_payment', 'out', '1111', '3333']);
  assert.equal(ok('CARDS: Payment of USD430.40 credited to Card 500000**4444 on 10-Dec-26 03:11:49 PM. Thank You.').kind, 'card_payment');
});

test('security words in a footer do not hide a real transaction, but login codes are dropped', () => {
  assert.equal(ok(s.appTransfer(at, '44', '26-12-10 16:00:00', '9000000000001', '10000001').text).kind, 'transfer_out');
  assert.equal(ignored('Use OTP: 123456 for transaction of BDT 506.18 at shop using Card#**3333.'), 'code');
  assert.equal(ignored('Your One-Time Password (OTP) is 123456. Never share OTP, PIN or CVV.'), 'code');
});

test('declines, bills, offers and messages without money are ignored', () => {
  assert.equal(ignored('Transaction declined for credit card ***3333. Limit of USD 300 exceeded.'), 'declined');
  assert.equal(ignored('Credit card 00000000, Dec 26 bill - Total BDT 5,000. Minimum due BDT 500.'), 'bill');
  assert.equal(ignored('Get up to Tk 500 cashback this weekend!'), 'promotion');
  assert.equal(ignored('Your request for Payment Update has been placed as per sl no: 202600000000. Help line: 00000'), 'no_amount');
});

test('an "ATM Cash" label is a withdrawal only when money leaves', () => {
  assert.equal(ok(s.alert(at, 'ATM Cash', '1,000.00', 'Credit', '10/12/2026', 'NPSB IBFT / 12345').text).kind, 'transfer_in');
  assert.equal(ok(s.alert(at, 'ATM Cash', '1,000.00', 'Debit', '10/12/2026', 'SAMPLE ATM').text).kind, 'cash_withdrawal');
});

test('paying a shop by QR is spending even when the bank calls it a transfer', () => {
  const r = ok(s.alert(at, 'TRANSFER', '460.00', 'Debit', '10/12/2026', 'APP Trans, BQR TO: A/C:9000000000000000001 , SAMPLE PHARMACY, 10000001').text);
  assert.equal(r.kind, 'spend');
  assert.match(r.note!, /SAMPLE PHARMACY/);
  assert.doesNotMatch(r.note!, /\d{5}/);
});

test('wallet SMS', () => {
  const pay = ok('Payment of Tk 30.00 to Sample Charity-1-RM00000 is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00');
  assert.deepEqual([pay.kind, pay.amount.minor, pay.balance?.minor, pay.ref], ['spend', 3000, 30327, 'AAA1BBB2CC']);
  const got = ok('You have received Tk 1,495.00 from 01700000000. Fee Tk 0.00. Balance Tk 1,514.32. TrxID AAA1BBB2CD at 10/12/2026 14:56');
  assert.deepEqual([got.kind, got.direction, got.amount.minor, got.fee], ['money_in', 'in', 149500, undefined]);
});

test('a layout never seen before still reads', () => {
  const r = ok('Dear Sir, you spent ৳২,৫০০ at Notun Dokan on 10-12-2026. A/C XX9876 bal ৳১০,০০০');
  assert.deepEqual([r.kind, r.amount.minor, r.balance?.minor, r.fromTail], ['spend', 250000, 1000000, '9876']);
});

test('money with no direction is reported as unclear, not guessed', () => {
  assert.equal(ignored('Notice regarding Tk 500 on A/C XX9876.'), 'unclear');
});
