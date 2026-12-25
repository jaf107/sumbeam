import assert from 'node:assert/strict';
import { test } from 'node:test';
import { match } from '../src/match.ts';
import { accounts, alert, appTransfer, bankToBank, bankToCard, cardPaid, cardPurchase, dualCard, message } from './samples.ts';

const run = (...messages: Parameters<typeof match>[0]) => match(messages, accounts);
const buy = (time: string, amount: string, balance: string, shop = 'SAMPLE SHOP', currency = 'BDT') =>
  cardPurchase(`2026-12-08T${time}Z`, shop, amount, `08/12/26, ${time}`.replace(/(\d\d):(\d\d):(\d\d)$/, (_, h, m, s) => `${String((+h + 6) % 12 || 12).padStart(2, '0')}:${m}:${s} ${+h + 6 >= 12 ? 'PM' : 'AM'}`), balance, currency);

test('the same purchase by email and SMS is one entry', () => {
  const r = run(buy('10:07:32', '1,395', '95,000'),
    message('BANK A', '2026-12-08T10:07:40Z', 'BDT 1,395 transacted at SAMPLE SHOP on 08/12/26 [04:07:30 PM BST] using Card#***3333. Available balance: BDT 95,000. Helpline 00000'));
  assert.equal(r.entries.length, 1);
  assert.equal(r.entries[0]!.messages.length, 2);
  assert.deepEqual(r.questions, []);
});

test('a blank zero balance does not stop a merge or break the balance check', () => {
  const r = run(buy('11:00:00', '100', '99,900'), buy('11:59:10', '4,000', '95,900'),
    message('app@bank-a.example', '2026-12-08T11:59:11Z', 'You have performed the following transaction\n| *From :* | | X 5000-00XX-XXXX-3333 |\n| *Merchant Name* | | SAMPLE SHOP |\n| *Amount* | | BDT 4,000.00 |\n| *Available Balance* | | BDT 0.00 |\n| *Payment Type* | | Scan to Pay |'));
  assert.equal(r.entries.length, 2);
  assert.deepEqual(r.questions, []);
});

test('two equal purchases stay separate when the balance dropped twice', () => {
  const r = run(buy('10:00:00', '250', '9,750'), buy('10:01:00', '250', '9,500'));
  assert.equal(r.entries.length, 2);
  assert.deepEqual(r.questions, []);
});

test('two equal alerts with no balance become a question', () => {
  const text = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
  const r = run(message('BANK A', '2026-12-08T10:00:00Z', text), message('BANK A', '2026-12-08T10:01:00Z', text));
  assert.deepEqual(r.questions.map((q) => q.type), ['possible_duplicate']);
});

test('charges given back without a message are noticed, and the final charge is kept', () => {
  const r = run(buy('10:59:00', '10', '100,000', 'CAFE'),
    buy('11:40:35', '2,500', '97,500'), buy('11:41:09', '2,500', '95,000'), // both charged
    buy('11:47:21', '1', '99,999'), // both came back
    buy('11:51:01', '2,500', '97,500'), // the 1 came back, then the real charge
    buy('11:54:36', '300', '97,200'));
  assert.equal(r.entries.length, 6);
  assert.deepEqual(r.questions.map((q) => q.type), ['possible_reversal', 'possible_reversal']);
  const kept = r.entries.filter((e) => !e.maybeReversed).reduce((sum, e) => sum + e.amount.minor, 0);
  assert.equal(kept, 281000);
});

test('a hold that is later released is not spending', () => {
  const r = run(buy('10:00:00', '100', '50,000'), buy('11:00:00', '500', '39,500'), buy('12:00:00', '500', '49,000'));
  assert.deepEqual(r.questions, []);
  assert.equal(r.explained[0]!.minor, 1000000);
});

test('foreign spending costs what left the taka balance', () => {
  const r = run(buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '47,491.20', 'SOFTWARE CO', 'USD'));
  assert.equal(r.entries[1]!.taka, 250880);
  assert.deepEqual(r.questions, []);
});

test('an odd foreign amount is not forced onto a purchase', () => {
  const r = run(buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '40,000', 'SOFTWARE CO', 'USD'));
  assert.equal(r.entries[1]!.taka, undefined);
  assert.equal(r.questions[0]!.type, 'missing_money');
});

test('a card with a separate dollar limit gets its taka cost when the bill is paid', () => {
  const r = run(dualCard('2026-12-08T10:00:00Z', 'PURCHASE', '100', 'BDT', '12/8/2026 4:00:00 PM', '200000'),
    dualCard('2026-12-08T11:00:00Z', 'PAYMENT', '400', 'USD', '12/8/2026 5:00:00 PM', 'USD 1000.00'),
    dualCard('2026-12-08T12:00:00Z', 'PURCHASE', '80', 'BDT', '12/8/2026 6:00:00 PM', '149920'));
  assert.equal(r.entries[1]!.taka, 5000000);
  assert.deepEqual(r.questions, []);
});

test('a bill paid from your own bank is one transfer', () => {
  const r = run(bankToCard('2026-12-08T10:00:00Z', '4,000.00', '60,000.00'), cardPaid('2026-12-08T10:00:40Z', '4,000', '2026-12-08 04:00:00 PM', '99,000'));
  assert.deepEqual(r.entries.map((e) => [e.kind, e.from, e.to]), [['transfer', 'bank', 'card']]);
});

test('three messages for one bill payment that arrives next day are one transfer', () => {
  const r = run(appTransfer('2026-12-16T06:43:11Z', '50000', '26-12-16 12:43:11', '5000000000004444', '10000001'),
    alert('2026-12-16T06:43:34Z', 'TRANSFER', '50,000.00', 'Debit', '17/12/2026', 'APP Trans, From A/C NO. 0002-0210002222 TO: A/C:5000000000004444 , X, BANK C'),
    dualCard('2026-12-17T11:53:34Z', 'PAYMENT', '50000', 'BDT', '12/17/2026 5:53:32 PM', '416840'));
  assert.deepEqual(r.entries.map((e) => [e.kind, e.from, e.to, e.messages.length]), [['transfer', 'savings', 'dual', 3]]);
});

test('a move between your banks pairs across the weekend but not after three working days', () => {
  const out = bankToBank('2026-12-10T10:00:00Z', '100,000.00', '50,000.00'); // Thursday
  const arrive = (day: number) => alert(`2026-12-${day}T11:00:00Z`, 'TRANSFER', '1,00,000.00', 'Credit', `${day}/12/2026`, 'BEFTN Inward');
  assert.equal(run(out, arrive(15)).entries.length, 1);
  assert.equal(run(out, arrive(17)).entries.length, 2);
});

test('money sent to someone else is not your own transfer', () => {
  const r = run(appTransfer('2026-12-08T10:00:00Z', '6600', '26-12-08 16:00:00', '0002-0210009999', '10000002'));
  assert.deepEqual(r.entries.map((e) => [e.kind, e.to]), [['transfer_out', 'ext:9999']]);
});

test('money that moved without a message becomes a question', () => {
  const r = run(bankToCard('2026-12-08T10:00:00Z', '4,000.00', '60,000.00'), bankToCard('2026-12-09T10:00:00Z', '1,000.00', '89,000.00'));
  assert.deepEqual(r.questions.map((q) => q.type === 'missing_money' && q.minor), [3000000]);
});

test('a detail in the second message settles a doubt from the first', () => {
  const r = run(appTransfer('2026-12-08T04:57:35Z', '460', '26-12-08 10:57:35', '9000000000000000001', '10000003', 'QR Transaction Transfer'),
    alert('2026-12-08T04:58:52Z', 'TRANSFER', '460.00', 'Debit', '08/12/2026', 'APP Trans, BQR TO: A/C:9000000000000000001 , SAMPLE PHARMACY'));
  assert.deepEqual([r.entries.length, r.entries[0]!.kind, r.questions], [1, 'spend', []]);
});

const toAccount = (time: string, amount: string, to: string, balance: string) => message('app@bank-a.example', time,
  `Dear Customer,\n\nYour A/C: 1**1111 has been Debited by Tk ${amount} and Credited to A/C: ${to}. Your A/C balance is now Tk. ${balance}`);

test("someone else's account with the same ending is not mistaken for yours", () => {
  const r = run(toAccount('2026-12-08T10:00:00Z', '31,000.00', '90000**111', '100,000.00'), toAccount('2026-12-08T11:00:00Z', '1,000.00', '1**1111', '99,000.00'));
  assert.deepEqual(r.entries.map((e) => [e.kind, e.from, e.to]), [['transfer_out', 'bank', 'ext:111'], ['transfer_out', 'bank', 'ext:1111']]);
  assert.deepEqual(r.questions, []);
});

test('income that arrives every month without a message is pointed out', () => {
  const r = run(bankToCard('2026-10-20T10:00:00Z', '1,000.00', '10,000.00'), bankToCard('2026-10-26T10:00:00Z', '1,000.00', '59,000.00'),
    bankToCard('2026-11-20T10:00:00Z', '1,000.00', '58,000.00'), bankToCard('2026-11-25T10:00:00Z', '1,000.00', '107,000.00'));
  assert.deepEqual(r.questions.map((q) => q.type === 'missing_money' && [q.minor, q.hint]),
    [[5000000, 'the same amount moved about a month apart'], [5000000, 'the same amount moved about a month apart']]);
});

test('a small change after a foreign purchase corrects its cost', () => {
  const r = run(buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '47,491.20', 'SOFTWARE CO', 'USD'), buy('12:00:00', '100', '47,386.20'));
  assert.equal(r.entries[1]!.taka, 251380);
  assert.deepEqual(r.questions, []);
});
