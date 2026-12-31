/**
 * The bridge to the message reader. The reader is written in Dart (see `reader/`) so the phone and the server read
 * every message the same way. `npm run build` turns it into the JavaScript file loaded here.
 */
import './reader-globals.ts';
import './compiled/reader.js';

/** What the reader found in one message. The server only stores it and hands it back. */
export type ReadResult = { status: 'read' | 'ignored' | 'unclear' | 'bill'; reading?: { direction: 'in' | 'out'; party?: string; isCard?: boolean; isCash?: boolean; fromTail?: string; toTail?: string } };

/** One entry ready to save, as `reader/lib/src/ledger.dart` makes it, with each message and the last digits it shows. */
export interface EntryRow {
  key: string;
  messages: { message: string; tails: string[] }[];
  [column: string]: unknown;
}

/** What one rebuild saves. Questions about entries list them in `about`. */
export interface Ledger {
  entries: EntryRow[];
  balances: { account: string; minor: number; currency: string; at: string; message: string }[];
  questions: { key: string; type: string; detail: object; about?: string[] }[];
  bills: { card: string; billed_on: string; due_on: string | null; amount_minor: number; minimum_minor: number | null; currency: string; message: string }[];
}

export interface LedgerInput {
  messages: { id: string; channel: string; sender: string; receivedAt: string; result: ReadResult }[];
  accounts: { id: string; name: string; type: string; tails: string[]; senders?: string[]; aliases?: string[]; merged_into: string | null; gone_at: string | null; closed_at?: string | null; limit_kind?: string | null }[];
  banks: Record<string, string>;
  answeredAccounts: string[];
  answeredParts: string[];
  /** The person's category of each shop, by its name in capitals. */
  shops?: Record<string, string>;
  /** Answered same-shop questions by key: the name kept, or null for "Different shops" (C31). */
  shopAnswers?: Record<string, string | null>;
  /** The day's rates, as the `rates` table keeps them (C34). */
  rates?: { day: string; currency: string; taka: number }[];
}

/** A typed entry and the read one it is the same payment as. The read one takes over what is in `changed`. */
export interface TypedPair {
  typed: string;
  read: string;
  changed: string[];
  party: string | null;
  note: string | null;
  label: string | null;
  kind: string | null;
  from_account: string | null;
  to_account: string | null;
}

/** One email as Gmail returns it. Only the parts the server itself uses are listed. */
export interface GmailMessage {
  id: string;
  internalDate: string;
}

const dart = (globalThis as unknown as {
  sumbeamReader: { version: number; read(text: string, receivedAt: string): string; explain(text: string, receivedAt: string): string; email(mail: string, receivedAt: string): string; sms(text: string, receivedAt: string): string; ledger(input: string): string; bankNames(rows: string): string; betterNames(input: string): string; pairTyped(input: string): string };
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

/**
 * Turns an email into plain text with long numbers hidden, and reads it. `text` is missing when nothing should be saved.
 * An SMS that the person's Shortcut sent on has `channel` 'sms' and the time the SMS came.
 */
export function readEmail(mail: GmailMessage, receivedAt: string): { channel?: 'sms'; receivedAt?: string; sender: string; senderName: string; text?: string; result?: ReadResult } {
  return JSON.parse(dart.email(JSON.stringify(mail), receivedAt));
}

/** Hides long numbers in an SMS and reads it. `text` is missing when nothing should be saved, as with login codes. */
export function readSms(text: string, receivedAt: string): { text?: string; result?: ReadResult } {
  return JSON.parse(dart.sms(text, receivedAt));
}

/** Matches all of a person's messages again and gives the rows to save. */
export function ledger(input: LedgerInput): Ledger {
  return JSON.parse(dart.ledger(JSON.stringify(input)));
}

/** What each bank calls itself, by the part of its address after the @. */
export function bankNames(rows: { sender: string; name: string }[]): Record<string, string> {
  return JSON.parse(dart.bankNames(JSON.stringify(rows)));
}

/** Accounts whose made-up name can become the bank's own. */
export function betterNames(accounts: { id: string; name: string; first_name: string | null; tails: string[] }[], banks: Record<string, string>): { id: string; name: string }[] {
  return JSON.parse(dart.betterNames(JSON.stringify({ accounts, banks })));
}

/** Pairs typed entries with the read ones that are the same payments. */
export function pairTyped(input: { typed: object[]; read: object[]; accounts: { id: string; merged_into: string | null }[] }): TypedPair[] {
  return JSON.parse(dart.pairTyped(JSON.stringify(input)));
}
