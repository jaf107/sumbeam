/** Same layouts as real messages. Every name, number, amount and balance here is invented. The reader's own samples are in `reader/test/samples.dart`. */

export interface Sample {
  id: string;
  sender: string;
  receivedAt: string;
  text: string;
}

let count = 0;
export const message = (sender: string, receivedAt: string, text: string): Sample => ({
  id: `m${++count}`, sender, receivedAt, text,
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
