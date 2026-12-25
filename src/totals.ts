import type { Entry } from './match.ts';

/** What you answered in the inbox. Nothing here is assumed. */
export interface Answers {
  /** Money someone sent back, and the purchases it was for. */
  paybacks?: { entry: string; purchases: string[] }[];
  /** Charges you confirmed were given back. */
  reversed?: string[];
}

export interface Cost {
  minor: number;
  /** True while a foreign purchase has no taka cost yet. */
  pending: boolean;
}

/** What each purchase really cost you, in poisha, after reversals and money sent back. */
export function costs(entries: Entry[], answers: Answers = {}, home = 'BDT'): Map<string, Cost> {
  const result = new Map<string, Cost>();
  for (const e of entries) {
    if (e.kind !== 'spend' && e.kind !== 'transfer_out') continue;
    const minor = e.amount.currency === home ? e.amount.minor : e.taka;
    result.set(e.id, { minor: answers.reversed?.includes(e.id) ? 0 : (minor ?? 0), pending: minor === undefined });
  }
  for (const { entry, purchases } of answers.paybacks ?? []) {
    const back = entries.find((e) => e.id === entry);
    if (!back) continue;
    let left = back.amount.minor;
    for (const id of purchases) {
      const cost = result.get(id);
      if (!cost) continue;
      const used = Math.min(left, cost.minor);
      cost.minor -= used;
      left -= used;
    }
  }
  return result;
}
