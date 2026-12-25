import assert from 'node:assert/strict';
import { test } from 'node:test';
import { emailSender, emailText, htmlToText, maskLongNumbers } from '../src/email.ts';
import { read } from '../src/read.ts';

const at = '2026-12-10T06:00:00Z';
const reading = (html: string) => {
  const r = read({ text: maskLongNumbers(htmlToText(html)), receivedAt: at });
  assert.equal(r.status, 'read');
  return (r as Extract<typeof r, { status: 'read' }>).reading;
};

test('a plain two-column table', () => {
  const r = reading(`<style>td{color:#111}</style><p>Dear Cardholder:</p><p>A transaction was made using your card:</p><table>
    <tr><td><b>Merchant Name</b></td><td>SAMPLE SHOP</td></tr><tr><td>Transacted Amount</td><td>1,250.00</td></tr>
    <tr><td>Transacted Currency</td><td>BDT</td></tr><tr><td>Available Balance</td><td>50,000.00</td></tr>
    <tr><td>Card Number (Only last 4 digits)</td><td>***3333</td></tr></table>`);
  assert.deepEqual([r.kind, r.amount.minor, r.fromTail, r.balance?.minor], ['spend', 125000, '3333', 5000000]);
});

test('a layout table around a details table, with an unclosed row', () => {
  const text = htmlToText('<table><tr><td><h1>Bank</h1><table><tr><tr><td>Amount:</td><td></td><td>TK&nbsp;500.00<br>(Debit)</td></tr><tr><td>Account:</td><td>021***222</td></tr></table></td></tr></table>');
  assert.equal(text, 'Bank\n| Amount: | TK 500.00 (Debit) |\n| Account: | 021***222 |');
});

test('Word markup and comments leave no trace', () => {
  assert.equal(htmlToText('<style><!-- p {margin:0} --></style><table><tr><td><p>Card Number<o:p></o:p></p></td><td><p>500000**4444</p></td></tr></table>'), '| Card Number | 500000**4444 |');
});

test('html is preferred, plain text is the fallback, and nested parts are found', () => {
  const data = (s: string) => Buffer.from(s).toString('base64url');
  const plain = { mimeType: 'text/plain', body: { data: data('৳ plain') } };
  const mail = (parts: object[]) => ({ id: '1', internalDate: '0', payload: { mimeType: 'multipart/mixed', parts: [{ mimeType: 'multipart/alternative', parts }], headers: [{ name: 'From', value: '"Bank <A>" <Alerts@Bank.example>' }] } });
  assert.equal(emailText(mail([plain, { mimeType: 'text/html', body: { data: data('<div>৳ html</div>') } }])), '৳ html');
  assert.equal(emailText(mail([plain])), '৳ plain');
  assert.equal(emailSender(mail([plain])), 'alerts@bank.example');
});

test('long numbers are masked, dates and amounts are not', () => {
  assert.equal(maskLongNumbers('card 5000001234563333, phone 01700-000123, on 2026-12-20 for 1,234,567.00'), 'card ************3333, phone *******0123, on 2026-12-20 for 1,234,567.00');
});
