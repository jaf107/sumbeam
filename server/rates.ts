import type { Db } from './db.ts';
import { json } from './web.ts';

/**
 * The day's exchange rates (C34). Once a day the database calls this, and it asks two public sources what one unit of
 * each currency costs in taka. The requests are plain and carry nothing about any person. A rate is saved only when the
 * sources agree, so a wrong or stale answer never becomes a row. When nothing passes, yesterday's rows stay.
 */

/** The currencies of the reader's fixed table (`_usualRates` in `reader/lib/src/match.dart`). Keep both the same. */
export const CURRENCIES = ['USD', 'EUR', 'GBP', 'CHF', 'CAD', 'AUD', 'NZD', 'INR', 'NPR', 'LKR', 'PKR', 'MVR', 'SGD', 'MYR',
  'THB', 'IDR', 'VND', 'CNY', 'HKD', 'JPY', 'KRW', 'AED', 'SAR', 'QAR', 'KWD', 'OMR', 'BHD', 'TRY'];

/** fawazahmed0's currency-api: free, no key, CC0, updated daily. The second address is its own mirror. */
const CURRENCY_API = [
  'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.json',
  'https://latest.currency-api.pages.dev/v1/currencies/usd.json',
];
/** ExchangeRate-API's open access: free, no key, updated daily. Its terms ask us to name it, as docs/live-system.md does. */
const ER_API = 'https://open.er-api.com/v6/latest/USD';

type Fetch = (url: string, init?: RequestInit) => Promise<Response>;

/** What one source says: the day its numbers are for, and taka for one unit of each currency. */
export interface Answer { source: string; day: string; taka: Map<string, number> }

/** Called by the database's schedule, with a secret only the two of them know. */
export async function handleRates(req: Request, db: Db, fetcher: Fetch = fetch): Promise<Response> {
  const [ok] = await db.query(
    "select 1 as ok from vault.decrypted_secrets where name = 'rates_cron' and decrypted_secret = $1", [req.headers.get('x-cron-secret') ?? '']);
  if (req.method !== 'POST' || !ok) return json({ error: 'forbidden' }, 403);
  return json(await saveRates(db, fetcher));
}

export async function saveRates(db: Db, fetcher: Fetch, now = new Date()): Promise<{ saved: number; skipped: string[] }> {
  const answers = await Promise.all([currencyApi(fetcher, now), erApi(fetcher, now)]);
  const last = new Map((await db.query<{ currency: string; taka: number }>(
    'select distinct on (currency) currency, taka::float8 as taka from public.rates order by currency, day desc')).map((r) => [r.currency, r.taka]));
  const { rows, skipped } = pick(answers[0], answers[1], last);
  // Only currency codes are logged: they are the same for everyone.
  if (skipped.length) console.warn(`rates: skipped ${skipped.join(' ')}`);
  if (!rows.length) {
    console.error('rates: nothing saved, the last rates stay');
    return { saved: 0, skipped };
  }
  await db.query(
    `insert into public.rates (day, currency, taka, source)
     select r.day, r.currency, r.taka, r.source from jsonb_to_recordset($1::text::jsonb) as r(day date, currency text, taka numeric, source text)
     on conflict (day, currency) do update set taka = excluded.taka, source = excluded.source`, [JSON.stringify(rows)]);
  return { saved: rows.length, skipped };
}

/**
 * Which rates to save. Both sources must agree within 3%. When only one answers, its rate must be within 20% of the last
 * one saved, so a real fall of the taka still arrives once both answer again.
 */
export function pick(first: Answer | undefined, second: Answer | undefined, last: Map<string, number>) {
  const rows: { day: string; currency: string; taka: number; source: string }[] = [];
  const skipped: string[] = [];
  const near = (a: number, b: number, apart: number) => Math.abs(a / b - 1) <= apart;
  for (const currency of CURRENCIES) {
    const a = first?.taka.get(currency), b = second?.taka.get(currency);
    const [answer, taka] = a !== undefined ? [first!, a] : [second, b];
    const before = last.get(currency);
    const fits = a !== undefined && b !== undefined ? near(a, b, 0.03) : taka !== undefined && before !== undefined && near(taka, before, 0.2);
    if (fits) rows.push({ day: answer!.day, currency, taka: taka!, source: answer!.source });
    else if (first || second) skipped.push(currency);
  }
  return { rows, skipped };
}

async function currencyApi(fetcher: Fetch, now: Date): Promise<Answer | undefined> {
  for (const url of CURRENCY_API) {
    const got = await fetchJson(fetcher, url) as { date?: unknown; usd?: Record<string, unknown> } | undefined;
    if (!got?.usd || typeof got.date !== 'string') continue;
    const usd = got.usd;
    return fresh({ source: 'currency-api', day: got.date, taka: toTaka((c) => (c === 'USD' ? 1 : usd[c.toLowerCase()]), usd.bdt) }, now);
  }
  return undefined;
}

async function erApi(fetcher: Fetch, now: Date): Promise<Answer | undefined> {
  const got = await fetchJson(fetcher, ER_API) as { result?: unknown; time_last_update_unix?: unknown; rates?: Record<string, unknown> } | undefined;
  if (got?.result !== 'success' || !got.rates || typeof got.time_last_update_unix !== 'number') return undefined;
  const rates = got.rates;
  const day = new Date(got.time_last_update_unix * 1000).toISOString().slice(0, 10);
  return fresh({ source: 'er-api', day, taka: toTaka((c) => (c === 'USD' ? 1 : rates[c]), rates.BDT) }, now);
}

/** Taka for one unit, from what one dollar buys of each currency. Anything that isn't a sensible number is left out. */
function toTaka(perDollar: (currency: string) => unknown, bdt: unknown): Map<string, number> {
  const ok = (n: unknown): n is number => typeof n === 'number' && Number.isFinite(n) && n > 0;
  const taka = new Map<string, number>();
  if (!ok(bdt)) return taka;
  for (const c of CURRENCIES) {
    const per = perDollar(c);
    if (ok(per)) taka.set(c, bdt / per);
  }
  return taka;
}

/** An answer more than two days old is a stale copy, perhaps from a cache. */
function fresh(answer: Answer, now: Date): Answer | undefined {
  const day = Date.parse(`${answer.day}T00:00:00Z`);
  return day > now.getTime() - 3 * 86_400_000 && day <= now.getTime() + 86_400_000 && answer.taka.size > 0 ? answer : undefined;
}

/** A GET with nothing of ours in it, at most 10 seconds and 1 MB. Any failure is undefined. */
async function fetchJson(fetcher: Fetch, url: string): Promise<unknown> {
  try {
    const res = await fetcher(url, { signal: AbortSignal.timeout(10_000) });
    if (!res.ok || !res.body) return undefined;
    const reader = res.body.getReader();
    const decoder = new TextDecoder();
    let text = '', size = 0;
    for (let part = await reader.read(); !part.done; part = await reader.read()) {
      size += part.value.length;
      if (size > 1_000_000) {
        await reader.cancel();
        return undefined;
      }
      text += decoder.decode(part.value, { stream: true });
    }
    return JSON.parse(text + decoder.decode());
  } catch {
    return undefined;
  }
}
