/// Same layouts as real messages. Every name, number, amount and balance here is invented. Never add real messages.
library;

import 'package:sumbeam_reader/sumbeam_reader.dart';

const accounts = [
  Account(id: 'bank', name: 'Bank A', type: 'bank', tails: ['1111'], aliases: ['Bank A']),
  Account(id: 'savings', name: 'Bank B', type: 'bank', tails: ['2222'], aliases: ['Bank B']),
  Account(id: 'card', name: 'Card A', type: 'card', tails: ['3333']),
  Account(id: 'dual', name: 'Card B', type: 'card', tails: ['4444']),
  Account(id: 'wallet', name: 'Wallet', type: 'wallet', senders: ['bkash']),
];

var _count = 0;

/// A message together with the text it was read from.
class Sample extends Message {
  Sample({
    required super.id,
    required super.channel,
    required super.sender,
    required super.receivedAt,
    required this.text,
  }) : super(result: read(text, receivedAt));

  final String text;
}

Sample message(String sender, String receivedAt, String text) => Sample(
  id: 'm${++_count}',
  channel: sender.contains('@') ? 'email' : 'sms',
  sender: sender,
  receivedAt: DateTime.parse(receivedAt),
  text: text,
);

String _table(Map<String, String> rows) => rows.entries.map((row) => '| *${row.key}* | ${row.value} |').join('\n');

Sample cardPurchase(
  String at,
  String shop,
  String amount,
  String printed,
  String balance, [
  String currency = 'BDT',
]) => message(
  'noreply@bank-a.example',
  at,
  'Dear Cardholder:\n\nThank you for using our Credit Card. A transaction was made using your card, details stated below:\n\n'
      '${_table({'Particulars': '*Details*', 'Merchant Name': shop, 'Transacted Amount': amount, 'Transacted Currency': currency, 'Transaction Date and Time': '$printed BST', 'Available Balance': balance, 'Card Number (Only last 4 digits)': '***3333'})}'
      '\n\nIf you did not originate this transaction, please call *00000*.',
);

Sample cardPaid(String at, String amount, String printed, String balance) => message(
  'noreply@bank-a.example',
  at,
  'Dear Cardholder:\n\nA payment was made for your credit card, details stated below:\n\n'
      '${_table({'Merchant Name': 'PAYMENT', 'Transacted Amount': amount, 'Transacted Currency': 'BDT', 'Transaction Date': printed, 'Available Balance': balance, 'Card Number (Only last 4 digits)': '***3333'})}',
);

Sample bankToCard(String at, String amount, String balance) => message(
  'app@bank-a.example',
  at,
  'Dear Cardholder,\n\nYour A/C: 1**1111 has been Debited by Tk $amount and Credited to Card No: 5000-00XX-XXXX-3333. Your A/C balance is now Tk $balance',
);

Sample bankToBank(String at, String amount, String balance) => message(
  'app@bank-a.example',
  at,
  'Dear Customer,\n\nYour A/C: 1**1111 has been debited by Tk $amount for EFT Instruction to A/C: 0**2222. Your A/C balance is Tk. $balance.',
);

/// [side] is 'Debit' or 'Credit'.
Sample alert(String at, String type, String amount, String side, String date, String remarks) => message(
  'noreply@bank-b.example',
  at,
  '| Dear Customer, $type Transaction of *TK $amount* $side ${side == 'Debit' ? 'from' : 'to'} account 021***222 on $date. *$side Transaction Details:* |\n'
      '| Account: | 021***222 |\n| Type: | $type |\n| Amount: | TK $amount ($side) |\n| Remarks: | $remarks |\n| Txn Date: | $date |\n\n'
      'Best Regards,\nBank B will never ask for your OTP/ CVV/ PIN.',
);

Sample appTransfer(
  String at,
  String amount,
  String printed,
  String to,
  String ref, [
  String type = 'Other Bank Transfer',
]) => message(
  'notify@bank-b.example',
  at,
  '    Transaction Alert\n\n   Transaction alert: $type of $amount BDT — details inside.\n\n   &#8646;\n\n   Transaction Details\n\n'
      '   From Account/Card Number\n   0002-0*****2222\n\n   To Account Number\n   $to\n\n   Transfer Amount\n   $amount\n\n'
      '   Transaction Currency\n   BDT\n\n   Transaction Date &amp; Time\n   $printed\n\n   Transaction Type\n   $type\n\n'
      '   Transaction Status\n   Successful\n\n   Transaction Reference Number\n   $ref\n\n'
      '   Stay alert: we will never ask for your password, PIN or OTP',
);

/// [type] is 'PURCHASE' or 'PAYMENT'.
Sample dualCard(String at, String type, String amount, String currency, String printed, String balance) => message(
  'alerts@bank-c.example',
  at,
  'Dear Valued Cardholder,\n\n'
      '${_table({' Card Number': '500000**4444', ' Transaction Date': printed, ' Transaction Amount': amount, ' Transaction Currency': currency, ' Transaction Type': type, ' Merchant Name': type == 'PAYMENT' ? 'CARDS CENTER' : 'SAMPLE UNIVERSITY', ' Available Amount': balance})}',
);

/// A wallet's Send Money SMS, from the wallet account's sender. [printed] is in Dhaka time, as "05/10/2026 09:30".
Sample sendMoney(String at, String amount, String balance, String printed, [String id = 'AB12CD34EF']) => message(
  'bkash',
  at,
  'You have sent Tk $amount to 01700000000. Fee Tk 0.00. Balance Tk $balance. TrxID $id at $printed',
);
