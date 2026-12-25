/** Amounts are whole minor units (poisha, cents), never decimals. */
export interface Money {
  minor: number;
  currency: string;
}

export interface Message {
  id: string;
  /** Open-ended on purpose: 'email', 'sms', and later 'statement' or 'voice'. */
  channel: string;
  sender: string;
  /** ISO time the message arrived. */
  receivedAt: string;
  text: string;
}

export type Kind =
  | 'spend'
  | 'cash_withdrawal'
  | 'card_payment'
  | 'transfer_out'
  | 'transfer_in'
  | 'money_in'
  | 'refund';

export interface Reading {
  kind: Kind;
  direction: 'in' | 'out';
  amount: Money;
  balance?: Money;
  fee?: Money;
  /** Last visible digits of the account money left or reached. */
  fromTail?: string;
  toTail?: string;
  party?: string;
  /** The remark on the transaction, such as the reason typed when sending money. */
  note?: string;
  /** The date the bank printed. It can be the processing day, so it is kept apart from the arrival time. */
  printedAt?: string;
  ref?: string;
  /** Reasons a person should check this reading. */
  doubts: string[];
}

export type ReadResult =
  | { status: 'read'; reading: Reading }
  | { status: 'ignored'; why: 'code' | 'declined' | 'promotion' | 'bill' | 'no_amount' }
  | { status: 'unclear'; why: string };

export interface Account {
  id: string;
  name: string;
  type: 'cash' | 'bank' | 'wallet' | 'card' | 'savings' | 'loan' | 'investment';
  /** Last digits as banks print them. Some print three digits, others four. */
  tails: string[];
  /** Used when a message names no account, as wallets do. */
  senders?: string[];
  /** Names other institutions use for this one, such as "Trust Bank". */
  aliases?: string[];
}
