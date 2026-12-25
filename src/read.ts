/**
 * Reads one message without any bank-specific template.
 * Anything uncertain is reported in `doubts` instead of being guessed.
 */
import type { Kind, Message, Money, Reading, ReadResult } from './types.ts';

const HOME = 'BDT';
const DHAKA_OFFSET_MINUTES = 6 * 60;

const CURRENCY = String.raw`(?:BDT|TK|Taka|US\$|USD|EUR|GBP|INR|SAR|AED|SGD|MYR|৳|টাকা|\$|€|£)`;
const NUMBER = String.raw`\d[\d,]*(?:\.\d+)?`;
const CURRENCY_CODES: Record<string, string> = {
  TK: 'BDT', TAKA: 'BDT', '৳': 'BDT', টাকা: 'BDT', $: 'USD', US$: 'USD', '€': 'EUR', '£': 'GBP',
};

type Role = 'amount' | 'balance' | 'fee' | 'due';
const ROLE_WORDS: [Role, RegExp][] = [
  ['balance', /balance|available|\bbal\b|\blimit\b|ব্যালেন্স|স্থিতি/gi],
  ['fee', /\bfee\b|\bcharges?\b|\bvat\b|\btips\b|ফি/gi],
  ['due', /\bdue\b|outstanding|\bbill -|minimum|\bmin\b|statement/gi],
];

const FOOTER =
  /\n\s*(?:best regards|sincerely|regards,|for any queries|for queries|if you did not|if you have any observation|stay alert|processing time)[\s\S]*$/i;
const LABEL =
  /^(?:from |to |transfer |transaction |beneficiary )?[a-z/ &]*(?:amount|currency|number|name|type|status|date & time|date|balance|fee)$/i;

const code = (c: string): string => CURRENCY_CODES[c.toUpperCase()] ?? c.toUpperCase();

/** "1,00,000.50" -> 10000050 without going through a decimal. */
export function toMinor(text: string): number {
  const [whole, part = ''] = text.replaceAll(',', '').split('.');
  return Number(whole) * 100 + Number((part + '00').slice(0, 2));
}

/** Turns tables and "label on one line, value on the next" layouts into "label: value" lines. */
export function normalise(raw: string): string {
  const text = raw
    .normalize('NFKC')
    .replace(/[০-৯]/g, (d) => String(d.charCodeAt(0) - 0x09e6))
    .replace(/&amp;/g, '&')
    .replace(/&[a-z]+;|&#\d+;/gi, ' ')
    .replace(/\*(?=[A-Za-z ])([^*\n|]+)\*/g, '$1');
  const lines = text.split(/\r?\n/).map((line) => {
    const t = line.trim();
    if (!t.startsWith('|')) return t;
    const cells = t.split('|').map((c) => c.replace(/^\s*\*?|\*?\s*$/g, '').replace(/[\s:]+$/, '').trim()).filter(Boolean);
    return cells.length > 1 ? `${cells[0]}: ${cells.slice(1).join(' ')}` : (cells[0] ?? '');
  });
  const out: string[] = [];
  const filled = lines.filter(Boolean);
  for (let i = 0; i < filled.length; i++) {
    const line = filled[i]!;
    const next = filled[i + 1];
    if (LABEL.test(line) && next && next.length < 60 && !LABEL.test(next)) {
      out.push(`${line}: ${next}`);
      i++;
    } else out.push(line);
  }
  return out.join('\n');
}

function roleOf(context: string): Role {
  let best: Role = 'amount';
  let at = -1;
  for (const [role, words] of ROLE_WORDS) {
    for (const m of context.matchAll(words)) if (m.index > at) [best, at] = [role, m.index];
  }
  return best;
}

interface Found { role: Role; minor: number; currency?: string }

function findMoney(text: string, flat: string): Found[] {
  const stated = /currency(?: code)?\s*:\s*([A-Z]{3})\b/i.exec(text)?.[1]?.toUpperCase();
  const keyed = new RegExp(
    String.raw`^\s*([A-Za-z][A-Za-z ()/0-9]*?)\s*:\s*(${CURRENCY})?\.?\s*(${NUMBER})\s*(?:\((?:debit|credit)\))?$`, 'gim');
  const rows: Found[] = [];
  for (const [, key, cur, n] of text.matchAll(keyed)) {
    if (!/amount|balance|fee|limit|due/i.test(key!)) continue;
    const role = roleOf(key!);
    // A bare balance is in home currency even when the purchase was foreign.
    rows.push({ role, minor: toMinor(n!), currency: cur ? code(cur) : role === 'balance' ? HOME : stated });
  }
  if (rows.some((r) => r.role === 'amount')) return rows;

  const inline = new RegExp(String.raw`(?<![A-Za-z])(${CURRENCY})\.?\s*(${NUMBER})|(${NUMBER})\s*(${CURRENCY})(?![A-Za-z])`, 'gi');
  const found: Found[] = [];
  let last = 0;
  for (const m of flat.matchAll(inline)) {
    const sentence = flat.slice(last, m.index).split(/(?<=[a-z0-9)])\.\s+|[;!]/i).at(-1)!;
    found.push({ role: roleOf(sentence), minor: toMinor((m[2] ?? m[3])!), currency: code((m[1] ?? m[4])!) });
    last = m.index + m[0].length;
  }
  return found;
}

const MONTHS = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];

/** Banks mix day-first, month-first and year-first dates, so the reading closest to the arrival time wins. */
export function findDate(flat: string, receivedAt: string): string | undefined {
  const clock = String.raw`(?:\D{1,4}(\d{1,2}):(\d\d)(?::(\d\d))?\s*([AP]M)?)?`;
  const received = Date.parse(receivedAt);
  const seen: number[] = [];
  const add = (y: number, mo: number, d: number, m: RegExpMatchArray, from: number) => {
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return;
    let hour = Number(m[from] ?? 0);
    const half = m[from + 3]?.toUpperCase();
    if (half === 'PM' && hour < 12) hour += 12;
    if (half === 'AM' && hour === 12) hour = 0;
    seen.push(Date.UTC(y < 100 ? 2000 + y : y, mo - 1, d, hour, Number(m[from + 1] ?? 0) - DHAKA_OFFSET_MINUTES, Number(m[from + 2] ?? 0)));
  };
  for (const m of flat.matchAll(new RegExp(String.raw`\b(20\d\d)-(\d\d)-(\d\d)${clock}`, 'gi'))) add(+m[1]!, +m[2]!, +m[3]!, m, 4);
  for (const m of flat.matchAll(new RegExp(String.raw`\b(\d{1,2})[-/ ]([A-Za-z]{3})[a-z]*[-/ ,]+(\d{4}|\d\d)\b${clock}`, 'gi')))
    add(+m[3]!, MONTHS.indexOf(m[2]!.toLowerCase()) + 1, +m[1]!, m, 4);
  for (const m of flat.matchAll(new RegExp(String.raw`(?<![\d-/])(\d{1,2})[-/](\d{1,2})[-/](\d{4}|\d\d)\b${clock}`, 'gi'))) {
    const [a, b, c] = [+m[1]!, +m[2]!, +m[3]!];
    add(c, b, a, m, 4);
    add(c, a, b, m, 4);
    if (m[1]!.length === 2 && c < 32) add(a, b, c, m, 4);
  }
  if (!seen.length) return undefined;
  seen.sort((x, y) => Math.abs(x - received) - Math.abs(y - received));
  return new Date(seen[0]!).toISOString();
}

function findTails(flat: string, direction: 'in' | 'out'): { fromTail?: string; toTail?: string } {
  const result: { fromTail?: string; toTail?: string } = {};
  const put = (side: 'fromTail' | 'toTail', tail: string) => {
    const now = result[side];
    if (!now || (tail.length > now.length && tail.endsWith(now))) result[side] = tail;
  };
  const masked = String.raw`[\dXx][\dXx-]*[*X]{2,}[\dXx*-]*?\d{3,4}|[*Xx]{2,}-?\d{3,4}`;
  const full = String.raw`\d[\d-]{8,}\d`;
  for (const m of flat.matchAll(new RegExp(String.raw`(?<![\w*])(?:${masked}|${full})(?!\d)`, 'g'))) {
    const before = flat.slice(Math.max(0, m.index - 45), m.index);
    const named = /(?:a\/c|account|\bac\b|card)[^.;]{0,34}$/i.test(before) || /\bfrom\b[^.;]*$/i.test(before);
    if (!named) continue; // a phone number, bill number or reference
    const digits = m[0].match(/\d+$/)![0].slice(-4);
    const words = [...before.matchAll(/\b(from|to|debited|using|your)\b/gi)].map((w) => w[1]!.toLowerCase());
    const cue = words.at(-1) === 'your' ? words.at(-2) : words.at(-1);
    if (cue === 'to') put('toTail', digits);
    else if (cue === 'from') put('fromTail', digits);
    else put(direction === 'out' ? 'fromTail' : 'toTail', digits);
  }
  return result;
}

function findParty(text: string, flat: string): string | undefined {
  const merchant = /^\s*merchant name\s*:\s*(.+)$/im.exec(text)?.[1]?.trim();
  if (merchant) return merchant;
  const patterns = [
    /\bat (?!\d)(.+?) on \d/,
    /\bfrom (01\d{9})/,
    /\bfrom (?!your\b|A\/C|any\b|account)([A-Z][^.]+?)(?: PLC)?\./,
    /\bto (?!your\b|A\/C|Card\b|avail|account)([A-Z0-9][^.]*?) (?:is\b|successful|on \d)/,
    /\bat ([A-Z][^.]+?)\./,
  ];
  for (const p of patterns) {
    const hit = p.exec(flat)?.[1]?.trim();
    if (hit) return hit;
  }
  return undefined;
}

function findNote(text: string): string | undefined {
  const raw = /^\s*(?:remarks?|narration|note|purpose|reason)\s*:\s*(.+)$/im.exec(text)?.[1];
  // Long numbers and ids are other people's accounts or references, which are not worth keeping here.
  const note = raw?.replace(/(?:\b\w+:)?[A-Za-z]{0,3}\d[\d-]{4,}/g, ' ').replace(/\s+([,/])/g, '$1').replace(/\s{2,}/g, ' ').replace(/^[\s,/;:]+|[\s,/;:]+$/g, '');
  return note || undefined;
}

const QR = /\b[a-z]?qr\b|scan to pay/i;
const CREDIT = /\bcredit(?:ed)?\b(?! ?card)|\breceived\b|\bdeposit(?:ed)?\b|\badd money\b|জমা/i;
const DEBIT =
  /\bdebit(?:ed)?\b(?! ?card)|transacted|purchase|\bspent\b|\bpaid\b|charged|used at|payment|transaction was made|transferred|transfer|cash ?out|withdraw|\bsent\b|send money|পেমেন্ট|খরচ|উত্তোলন/i;

function classify(flat: string): { kind: Kind; direction: 'in' | 'out' } | undefined {
  if (/revers|refund/i.test(flat)) return { kind: 'refund', direction: 'in' };
  const toCard = /credited to (?:your [\w ]*credit )?card|payment was made for your credit card|transaction type: payment\b/i.test(flat);
  if (toCard) return { kind: 'card_payment', direction: /\bdebited\b/i.test(flat) ? 'out' : 'in' };
  const credit = flat.search(CREDIT);
  const debit = flat.search(DEBIT);
  if (credit < 0 && debit < 0) return undefined;
  // "Payment received" and "TRANSFER Txn ... CREDIT" are both money in, so an explicit credit word beats a generic one.
  const explicitDebit = flat.search(/\bdebit(?:ed)?\b(?! ?card)/i);
  const isIn = credit >= 0 && (explicitDebit < 0 || credit < explicitDebit);
  if (!isIn && /\batm\b|cash ?out|withdraw|উত্তোলন/i.test(flat)) return { kind: 'cash_withdrawal', direction: 'out' };
  // Paying a shop by QR is spending, even though banks file it under transfers.
  if (!isIn && QR.test(flat)) return { kind: 'spend', direction: 'out' };
  const transfer = /transfer|\beft\b|beftn|npsb|send money|\bsent\b|ibanking|trust money/i.test(flat);
  if (isIn) return { kind: transfer ? 'transfer_in' : 'money_in', direction: 'in' };
  return { kind: transfer ? 'transfer_out' : 'spend', direction: 'out' };
}

export function read(message: Pick<Message, 'text' | 'receivedAt'>): ReadResult {
  const full = normalise(message.text);
  // Bank footers mention OTPs and phone numbers, so they are cut before anything is judged.
  const text = normalise(message.text.replace(FOOTER, ''));
  const flat = text.replace(/\s+/g, ' ').trim();

  if (/\b(?:otp|pin|password|code)\b\W{0,3}(?:is|:)?\W{0,3}\d{4,8}\b|\b\d{4,8} is your\b/i.test(full)) return { status: 'ignored', why: 'code' };
  if (/declined|\bfailed\b|unsuccessful|insufficient/i.test(flat)) return { status: 'ignored', why: 'declined' };

  const money = findMoney(text, flat);
  const amount = money.find((m) => m.role === 'amount');
  const balance = money.find((m) => m.role === 'balance');
  if (money.some((m) => m.role === 'due') || /\bbill - total|minimum due/i.test(flat)) return { status: 'ignored', why: 'bill' };
  if (!amount) return { status: 'ignored', why: 'no_amount' };

  const hasAccount = /[*X]{2,}-?\d{3,4}\b/i.test(flat);
  if (/cashback|\boffer\b|discount|\bup to\b|\bwin\b/i.test(flat) && !hasAccount && !balance) return { status: 'ignored', why: 'promotion' };

  const type = classify(flat);
  if (!type) return { status: 'unclear', why: 'No word says whether money came in or went out.' };

  const tails = findTails(flat, type.direction);
  // Money that goes from one account to another is a transfer, even if the message never says so.
  if (type.kind === 'spend' && tails.fromTail && tails.toTail && !QR.test(flat) && !/^\s*merchant/im.test(text)) type.kind = 'transfer_out';

  const doubts: string[] = [];
  const currency = amount.currency ?? HOME;
  if (!amount.currency) doubts.push('No currency was stated.');
  const fee = money.find((m) => m.role === 'fee' && m.minor > 0);
  const party = findParty(text, flat);
  const note = findNote(text);
  if (type.kind === 'spend' && !party && !note) doubts.push('No shop or person was named.');

  const asMoney = (m: Found): Money => ({ minor: m.minor, currency: m.currency ?? HOME });
  const reading: Reading = {
    ...type,
    amount: { minor: amount.minor, currency },
    ...tails,
    doubts,
  };
  if (balance) reading.balance = asMoney(balance);
  if (fee) reading.fee = asMoney(fee);
  if (party) reading.party = party;
  if (note) reading.note = note;
  const printedAt = findDate(flat, message.receivedAt);
  if (printedAt) reading.printedAt = printedAt;
  const ref = /(?:TrxID|Txn ?ID|TrnUniqueId|Ref(?:erence)?(?: (?:No|Number))?)\W+([A-Z0-9]{6,})/i.exec(flat)?.[1];
  if (ref) reading.ref = ref;
  return { status: 'read', reading };
}
