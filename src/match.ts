/**
 * Turns readings into entries: one entry per real event.
 * It merges only on strong evidence and asks a question otherwise.
 */
import { read } from './read.ts';
import type { Account, Kind, Message, Money, Reading } from './types.ts';

const MINUTE = 60_000;
const DAY = 24 * 60 * MINUTE;
const DUPLICATE_WINDOW = 10 * MINUTE;
const LATE_COPY_WINDOW = DAY;
const TRANSFER_WORKING_DAYS = 3;
const PAYBACK_WINDOW = 7 * DAY;
const COMMON_WORDS = new Set(['app', 'trans', 'transfer', 'payment', 'inward', 'bank', 'ltd', 'from', 'account', 'the', 'shop', 'dhaka', 'bangladesh']);

interface Stated extends Money { account: string; at: number; sender: string; channel: string }

export interface Entry {
  id: string;
  kind: Kind | 'transfer';
  /** An account id, or "ext:1234" for an account that is not yours. */
  from?: string;
  to?: string;
  amount: Money;
  /** Real cost in home currency, when the balance shows it. */
  taka?: number;
  at: number;
  arrivedAt?: number;
  party?: string;
  note?: string;
  messages: string[];
  stated: Stated[];
  /** Clock times the bank printed, when it printed a time and not only a date. */
  clocks: number[];
  refs: string[];
  /** Reasons to check this entry. A second message that settles one removes it. */
  doubts: string[];
  /** Set when the balance suggests this charge was given back. */
  maybeReversed?: boolean;
}

export type Question =
  | { type: 'possible_duplicate'; entries: string[] }
  | { type: 'possible_transfer'; entries: string[] }
  | { type: 'possible_payback'; entry: string; purchases: string[] }
  | { type: 'possible_reversal'; account: string; minor: number; entries: string[] }
  | { type: 'missing_money'; account: string; currency: string; minor: number; after: number; before: number; hint?: string }
  | { type: 'check_reading'; entries: string[]; why: string };

export interface Result {
  entries: Entry[];
  questions: Question[];
  /** `unclear` marks money the reader could not understand, which a person should see. */
  ignored: { message: string; why: string; unclear: boolean }[];
  /** Gaps the app worked out by itself, kept so they can be shown. */
  explained: { account: string; minor: number; why: string }[];
}

function printedClock(iso?: string): number | undefined {
  // A bare date is read as midnight in Dhaka, which says nothing about the time.
  return iso && !iso.endsWith('T18:00:00.000Z') ? Date.parse(iso) : undefined;
}

/** Friday and Saturday are the weekend in Bangladesh. */
function workingDaysBetween(from: number, to: number): number {
  let days = 0;
  for (let t = from + DAY; t <= to; t += DAY) if (![5, 6].includes(new Date(t + 6 * 60 * MINUTE).getUTCDay())) days++;
  return days;
}

export function match(messages: Message[], accounts: Account[], opts: { rates?: Record<string, number> } = {}): Result {
  const rates: Record<string, number> = { USD: 125, ...opts.rates };
  const mine = (id?: string) => accounts.find((a) => a.id === id);
  const byTail = (tail: string | undefined, side: 'own' | 'other') => {
    if (!tail) return undefined;
    // Three digits are enough for the account a message is about, but not to claim the other side is yours too.
    const hit = (side === 'own' || tail.length > 3) && accounts.find((a) => a.tails.some((t) => t.endsWith(tail) || tail.endsWith(t)));
    return hit ? hit.id : `ext:${tail}`;
  };
  const byName = (name?: string) => name && accounts.find((a) => a.aliases?.some((x) => name.toLowerCase().includes(x.toLowerCase())))?.id;
  const bySender = (sender: string) => accounts.find((a) => a.senders?.some((s) => sender.toLowerCase().includes(s.toLowerCase())))?.id;

  const entries: Entry[] = [];
  const questions: Question[] = [];
  const ignored: Result['ignored'] = [];
  const explained: Result['explained'] = [];

  const sorted = [...messages].sort((a, b) => a.receivedAt.localeCompare(b.receivedAt));
  for (const m of sorted) {
    const result = read(m);
    if (result.status !== 'read') {
      ignored.push({ message: m.id, why: result.why, unclear: result.status === 'unclear' });
      continue;
    }
    add(m, result.reading);
  }
  for (const e of entries) if (e.doubts.length) questions.push({ type: 'check_reading', entries: [e.id], why: e.doubts.join(' ') });
  pairTransfers();
  checkBalances();
  findPaybacks();
  return { entries, questions, ignored, explained };

  function add(m: Message, r: Reading): void {
    const at = Date.parse(m.receivedAt);
    let from = byTail(r.fromTail, r.direction === 'out' ? 'own' : 'other');
    let to = byTail(r.toTail, r.direction === 'in' ? 'own' : 'other');
    // Someone else's account can end in the same digits as yours.
    if (from && from === to) r.direction === 'out' ? (to = `ext:${r.toTail}`) : (from = `ext:${r.fromTail}`);
    if (r.direction === 'out') from ??= bySender(m.sender);
    else {
      to ??= bySender(m.sender);
      from ??= byName(r.party) || undefined;
    }
    const own = r.direction === 'out' ? from : to;
    const stated: Stated[] = r.balance && own && mine(own)
      ? [{ ...r.balance, account: own, at, sender: m.sender, channel: m.channel }] : [];
    const clock = printedClock(r.printedAt);
    const next: Entry = {
      id: m.id, kind: r.kind, amount: r.amount, at, messages: [m.id], stated, refs: r.ref ? [r.ref] : [], doubts: r.doubts,
      clocks: clock === undefined ? [] : [clock],
      ...(from && { from }), ...(to && { to }), ...(r.party && { party: r.party }), ...(r.note && { note: r.note }),
    };

    let twin: Entry | undefined;
    let unsure: Entry | undefined;
    for (const e of [...entries].reverse()) {
      if (at - e.at > LATE_COPY_WINDOW) break;
      if (e.amount.minor !== next.amount.minor || e.amount.currency !== next.amount.currency) continue;
      if ((e.from && from && e.from !== from) || (e.to && to && e.to !== to)) continue;
      if (!((from && e.from === from) || (to && e.to === to))) continue;
      const mineNow = stated[0];
      const theirs = mineNow && e.stated.filter((s) => s.account === mineNow.account && s.currency === mineNow.currency);
      const sameBalance = theirs?.some((s) => s.minor === mineNow!.minor);
      // A zero balance beside a real one is a blank field, not a reading.
      const otherBalance = theirs?.some((s) => s.minor !== mineNow!.minor && s.minor > 0 && mineNow!.minor > 0);
      // A charge that was given back and made again lands on the same balance at a different time.
      if (sameBalance && clock !== undefined && e.clocks.length && e.clocks.every((c) => Math.abs(c - clock) > 2 * MINUTE)) continue;
      if (sameBalance || next.refs.some((x) => e.refs.includes(x))) { twin = e; break; }
      if (otherBalance) continue;
      if (at - e.at > DUPLICATE_WINDOW) continue;
      const sameSender = e.messages.some((id) => {
        const other = messages.find((x) => x.id === id)!;
        return other.sender === m.sender && other.channel === m.channel;
      });
      if (sameSender) unsure ??= e;
      else twin ??= e;
    }
    if (twin) {
      twin.messages.push(m.id);
      twin.stated.push(...stated);
      twin.refs.push(...next.refs);
      twin.clocks.push(...next.clocks);
      twin.doubts = twin.doubts.filter((d) => r.doubts.includes(d));
      twin.from ??= from!;
      twin.to ??= to!;
      if (!twin.from) delete twin.from;
      if (!twin.to) delete twin.to;
      if (r.party && !twin.party) twin.party = r.party;
      if (r.note && !twin.note) twin.note = r.note;
      if (twin.kind === 'transfer_out' || twin.kind === 'spend') if (mine(twin.to)) twin.kind = 'transfer';
    } else {
      entries.push(next);
      if (unsure) questions.push({ type: 'possible_duplicate', entries: [unsure.id, next.id] });
    }
  }

  function pairTransfers(): void {
    for (const out of [...entries]) {
      if (!mine(out.from) || !['transfer_out', 'transfer', 'card_payment'].includes(out.kind) || out.arrivedAt) continue;
      if (out.to && !mine(out.to)) continue;
      const fits = entries.filter((e) => e !== out && !e.from && mine(e.to) && e.to !== out.from
        && ['transfer_in', 'money_in', 'card_payment'].includes(e.kind)
        && e.amount.minor === out.amount.minor && e.amount.currency === out.amount.currency
        && (!out.to || out.to === e.to)
        && e.at >= out.at - DUPLICATE_WINDOW && workingDaysBetween(out.at, e.at) <= TRANSFER_WORKING_DAYS);
      if (out.to && fits[0]) {
        const arrival = fits[0];
        out.arrivedAt = arrival.at;
        out.messages.push(...arrival.messages);
        out.stated.push(...arrival.stated);
        out.kind = 'transfer';
        entries.splice(entries.indexOf(arrival), 1);
      } else if (fits.length) questions.push({ type: 'possible_transfer', entries: [out.id, ...fits.map((f) => f.id)] });
    }
    for (const e of entries) if (mine(e.from) && mine(e.to)) e.kind = 'transfer';
  }

  /** Money from someone else that looks like their share of something you paid for. Always asked, never assumed. */
  function findPaybacks(): void {
    const words = (e: Entry) => [...new Set(`${e.party ?? ''} ${e.note ?? ''}`.toLowerCase().match(/\p{L}{3,}/gu) ?? [])].filter((w) => !COMMON_WORDS.has(w));
    const uses = new Map<string, number>();
    for (const e of entries) if (e.note) for (const w of words(e)) uses.set(w, (uses.get(w) ?? 0) + 1);
    // A word on many remarks is the bank's own wording, not a reason someone typed.
    const telling = (e: Entry) => words(e).filter((w) => (uses.get(w) ?? 0) < 4);
    const alike = (a: string, b: string) => a === b || (Math.min(a.length, b.length) >= 4 && (a.startsWith(b) || b.startsWith(a)));

    for (const e of entries) {
      if (!mine(e.to) || mine(e.from) || !['transfer_in', 'money_in'].includes(e.kind)) continue;
      const before = entries.filter((p) => ['spend', 'transfer_out'].includes(p.kind) && mine(p.from) && !p.maybeReversed
        && p.amount.currency === e.amount.currency && p.at < e.at && e.at - p.at <= PAYBACK_WINDOW);
      const mentioned = before.filter((p) => telling(p).some((a) => telling(e).some((b) => alike(a, b))));
      const sameAmount = before.filter((p) => p.amount.minor === e.amount.minor && e.at - p.at <= 2 * DAY);
      const fits = mentioned.length ? mentioned : sameAmount;
      if (fits.reduce((sum, p) => sum + p.amount.minor, 0) >= e.amount.minor) {
        questions.push({ type: 'possible_payback', entry: e.id, purchases: fits.map((p) => p.id) });
      }
    }
  }

  function checkBalances(): void {
    const pools = new Map<string, { account: string; currency: string }>();
    for (const e of entries) for (const s of e.stated) pools.set(`${s.account} ${s.currency}`, s);

    for (const { account, currency } of pools.values()) {
      const legs = entries
        .filter((e) => e.from === account || e.to === account)
        .map((e) => ({
          e,
          sign: e.to === account ? 1 : -1,
          at: e.to === account ? (e.arrivedAt ?? e.at) : e.at,
          stated: e.stated.find((s) => s.account === account && s.currency === currency && s.minor > 0),
          elsewhere: e.stated.some((s) => s.account === account && s.currency !== currency),
        }))
        .sort((a, b) => a.at - b.at);

      let expected: number | undefined;
      let checkedAt = 0;
      const gaps: { minor: number; after: number; before: number; open: boolean }[] = [];
      legs.forEach(({ e, sign, at, stated, elsewhere }, index) => {
        const foreign = e.amount.currency !== currency;
        if (!foreign && expected !== undefined) expected += sign * e.amount.minor;
        if (!stated) return;
        if (expected === undefined) {
          [expected, checkedAt] = [stated.minor, at];
          return;
        }
        let gap = stated.minor - expected;
        if (foreign && !elsewhere) {
          const rate = Math.abs(gap) / e.amount.minor;
          const usual = rates[e.amount.currency];
          if (Math.sign(gap) === sign && (!usual || Math.abs(rate / usual - 1) < 0.05)) {
            e.taka = Math.abs(gap);
            rates[e.amount.currency] = rate;
            gap = 0;
          }
        }
        if (gap) gaps.push(explain(gap, index, checkedAt, at));
        [expected, checkedAt] = [stated.minor, at];
      });

      function explain(minor: number, index: number, after: number, before: number) {
        const gap = { minor, after, before, open: false };
        const held = gaps.find((g) => g.open && g.minor === -minor && before - g.before < 14 * DAY);
        if (held) {
          held.open = false;
          explained.push({ account, minor: Math.abs(minor), why: 'held and then released' });
          return gap;
        }
        // Card networks settle a few days later at a slightly different rate.
        const settled = legs.slice(0, index).reverse().find((l) => l.sign < 0 && l.e.taka && l.e.amount.currency !== currency && before - l.at < 5 * DAY && Math.abs(minor) < l.e.taka * 0.01);
        if (settled) {
          settled.e.taka! -= minor;
          explained.push({ account, minor: Math.abs(minor), why: 'final exchange rate on a foreign purchase' });
          return gap;
        }
        const recent = legs.slice(Math.max(0, index - 5), index).filter((l) => l.sign < 0 && !l.e.maybeReversed && before - l.at < 2 * DAY);
        if (minor > 0) {
          const set = subset(recent.map((l) => l.e), minor);
          if (set) {
            for (const e of set) e.maybeReversed = true;
            questions.push({ type: 'possible_reversal', account, minor, entries: set.map((e) => e.id) });
            return gap;
          }
        } else {
          const bill = entries.find((e) => e.to === account && e.amount.currency !== currency && e.at > after && e.at <= before
            && Math.abs(-minor / e.amount.minor / (rates[e.amount.currency] ?? Infinity) - 1) < 0.05);
          if (bill) {
            bill.taka = -minor;
            explained.push({ account, minor: -minor, why: `paid the ${bill.amount.currency} bill` });
            return gap;
          }
        }
        gap.open = true;
        return gap;
      }

      for (const g of gaps) {
        if (!g.open) continue;
        const usd = Math.abs(g.minor) / rates.USD!;
        const hint = mine(account)?.type === 'card' && usd >= 100 && Math.abs(usd - Math.round(usd / 100) * 100) < 0.5 ? `exactly USD ${Math.round(usd / 100)} at your usual rate` : undefined;
        const monthly = gaps.some((o) => o.minor === g.minor && Math.abs(o.before - g.before) > 20 * DAY && Math.abs(o.before - g.before) < 40 * DAY);
        const why = monthly ? 'the same amount moved about a month apart' : hint;
        questions.push({ type: 'missing_money', account, currency, minor: g.minor, after: g.after, before: g.before, ...(why && { hint: why }) });
      }
    }
  }
}

/** The latest few charges that add up exactly to the amount given back, or undefined. */
function subset(entries: Entry[], target: number): Entry[] | undefined {
  const list = [...entries].reverse();
  for (let mask = 1; mask < 1 << list.length; mask++) {
    const pick = list.filter((_, i) => mask & (1 << i));
    if (pick.reduce((sum, e) => sum + e.amount.minor, 0) === target) return pick.reverse();
  }
  return undefined;
}
