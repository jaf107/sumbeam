/** Same layouts as real messages. Every name, number, amount and balance here is invented. */
import type { Account, Message } from '../src/types.ts';

export const accounts: Account[] = [
  { id: 'bank', name: 'Bank A', type: 'bank', tails: ['1111'], aliases: ['Bank A'] },
  { id: 'savings', name: 'Bank B', type: 'bank', tails: ['2222'], aliases: ['Bank B'] },
  { id: 'card', name: 'Card A', type: 'card', tails: ['3333'] },
  { id: 'dual', name: 'Card B', type: 'card', tails: ['4444'] },
  { id: 'wallet', name: 'Wallet', type: 'wallet', tails: [], senders: ['bkash'] },
];

let count = 0;
export const message = (sender: string, receivedAt: string, text: string): Message => ({
  id: `m${++count}`, channel: sender.includes('@') ? 'email' : 'sms', sender, receivedAt, text,
});

const table = (rows: [string, string][]) => rows.map(([k, v]) => `| *${k}* | ${v} |`).join('\n');

export const cardPurchase = (at: string, shop: string, amount: string, printed: string, balance: string, currency = 'BDT') =>
  message('noreply@bank-a.example', at, `Dear Cardholder:\n\nThank you for using our Credit Card. A transaction was made using your card, details stated below:\n\n${table([
    ['Particulars', '*Details*'], ['Merchant Name', shop], ['Transacted Amount', amount], ['Transacted Currency', currency],
    ['Transaction Date and Time', `${printed} BST`], ['Available Balance', balance], ['Card Number (Only last 4 digits)', '***3333'],
  ])}\n\nIf you did not originate this transaction, please call *00000*.`);

export const cardPaid = (at: string, amount: string, printed: string, balance: string) =>
  message('noreply@bank-a.example', at, `Dear Cardholder:\n\nA payment was made for your credit card, details stated below:\n\n${table([
    ['Merchant Name', 'PAYMENT'], ['Transacted Amount', amount], ['Transacted Currency', 'BDT'],
    ['Transaction Date', printed], ['Available Balance', balance], ['Card Number (Only last 4 digits)', '***3333'],
  ])}`);

export const bankToCard = (at: string, amount: string, balance: string) =>
  message('app@bank-a.example', at, `Dear Cardholder,\n\nYour A/C: 1**1111 has been Debited by Tk ${amount} and Credited to Card No: 5000-00XX-XXXX-3333. Your A/C balance is now Tk ${balance}`);

export const bankToBank = (at: string, amount: string, balance: string) =>
  message('app@bank-a.example', at, `Dear Customer,\n\nYour A/C: 1**1111 has been debited by Tk ${amount} for EFT Instruction to A/C: 0**2222. Your A/C balance is Tk. ${balance}.`);

export const alert = (at: string, type: string, amount: string, side: 'Debit' | 'Credit', date: string, remarks: string) =>
  message('noreply@bank-b.example', at, `| Dear Customer, ${type} Transaction of *TK ${amount}* ${side} ${side === 'Debit' ? 'from' : 'to'} account 021***222 on ${date}. *${side} Transaction Details:* |\n| Account: | 021***222 |\n| Type: | ${type} |\n| Amount: | TK ${amount} (${side}) |\n| Remarks: | ${remarks} |\n| Txn Date: | ${date} |\n\nBest Regards,\nBank B will never ask for your OTP/ CVV/ PIN.`);

export const appTransfer = (at: string, amount: string, printed: string, to: string, ref: string, type = 'Other Bank Transfer') =>
  message('notify@bank-b.example', at, `    Transaction Alert\n\n   Transaction alert: ${type} of ${amount} BDT — details inside.\n\n   &#8646;\n\n   Transaction Details\n\n   From Account/Card Number\n   0002-0*****2222\n\n   To Account Number\n   ${to}\n\n   Transfer Amount\n   ${amount}\n\n   Transaction Currency\n   BDT\n\n   Transaction Date &amp; Time\n   ${printed}\n\n   Transaction Type\n   ${type}\n\n   Transaction Status\n   Successful\n\n   Transaction Reference Number\n   ${ref}\n\n   Stay alert: we will never ask for your password, PIN or OTP`);

export const dualCard = (at: string, type: 'PURCHASE' | 'PAYMENT', amount: string, currency: string, printed: string, balance: string) =>
  message('alerts@bank-c.example', at, `Dear Valued Cardholder,\n\n${table([
    [' Card Number', '500000**4444'], [' Transaction Date', printed], [' Transaction Amount', amount], [' Transaction Currency', currency],
    [' Transaction Type', type], [' Merchant Name', type === 'PAYMENT' ? 'CARDS CENTER' : 'SAMPLE UNIVERSITY'], [' Available Amount', balance],
  ])}`);
