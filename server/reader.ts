/**
 * The bridge to the message reader. The reader is written in Dart (see `reader/`) so the phone and the server read
 * every message the same way. `npm run build` turns it into the JavaScript file loaded here.
 */
import './reader-globals.ts';
import './compiled/reader.js';

export interface Account {
  id: string;
  name: string;
  type: string;
  tails: string[];
  senders?: string[];
  aliases?: string[];
}

export interface Message {
  id: string;
  channel: string;
  sender: string;
  /** ISO time the message arrived. */
  receivedAt: string;
  result: ReadResult;
}

/** What the reader found in one message. The server only stores it and hands it back. */
export type ReadResult = { status: 'read' | 'ignored' | 'unclear'; reading?: { direction: 'in' | 'out'; party?: string; isCard?: boolean; isCash?: boolean; fromTail?: string; toTail?: string } };

export interface Entry {
  id: string;
  kind: string;
  /** An account id, or 'ext:' and the last digits of an account that isn't the person's. */
  from?: string;
  to?: string;
  /** Whole minor units (poisha, cents), never decimals. */
  amount: { minor: number; currency: string };
  taka?: number;
  /** The taka cost is worked out from a rate, because no balance has shown the real one yet. */
  isRough?: boolean;
  /** ISO times. */
  at: string;
  arrivedAt?: string;
  party?: string;
  note?: string;
  messages: string[];
  /** Balances the bank printed. */
  stated: { account: string; minor: number; currency: string; at: string; message: string }[];
}

export type Question =
  | { type: 'missing_money'; account: string; currency: string; minor: number; after: number; before: number; monthAgo?: number; related?: string[] }
  | { type: 'shared_payment'; purchase: string; parts: string[] }
  | { type: 'possible_payback'; entry: string; purchases: string[] }
  | { type: 'possible_duplicate' | 'possible_reversal' | 'possible_transfer' | 'check_reading'; entries: string[] };

export interface MatchResult {
  entries: Entry[];
  questions: Question[];
  ignored: { message: string; why: string; unclear?: boolean }[];
}

/** One email as Gmail returns it. Only the parts the server itself uses are listed. */
export interface GmailMessage {
  id: string;
  internalDate: string;
}

const dart = (globalThis as unknown as {
  sumbeamReader: { version: number; read(text: string, receivedAt: string): string; explain(text: string, receivedAt: string): string; email(mail: string, receivedAt: string): string; sms(text: string, receivedAt: string): string; match(messages: string, accounts: string): string };
}).sumbeamReader;

/** Words of a message that decided how it was read. The places are positions in the explained text. */
export interface Piece { what: string; words: string; says?: string; start?: number; end?: number }

/** Goes up when the rules change. */
export const readerVersion = dart.version;

export function read(text: string, receivedAt: string): ReadResult {
  return JSON.parse(dart.read(text, receivedAt));
}

/** The message in a readable form, and the pieces of it that were used. */
export function explain(text: string, receivedAt: string): { text: string; pieces: Piece[] } {
  return JSON.parse(dart.explain(text, receivedAt));
}

/** Turns an email into plain text with long numbers hidden, and reads it. `text` is missing when nothing should be saved. */
export function readEmail(mail: GmailMessage, receivedAt: string): { sender: string; senderName: string; text?: string; result?: ReadResult } {
  return JSON.parse(dart.email(JSON.stringify(mail), receivedAt));
}

/** Hides long numbers in an SMS and reads it. `text` is missing when nothing should be saved, as with login codes. */
export function readSms(text: string, receivedAt: string): { text?: string; result?: ReadResult } {
  return JSON.parse(dart.sms(text, receivedAt));
}

/** Turns a person's messages into entries and inbox questions. */
export function match(messages: Message[], accounts: Account[]): MatchResult {
  return JSON.parse(dart.match(JSON.stringify(messages), JSON.stringify(accounts)));
}
