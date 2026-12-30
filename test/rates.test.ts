import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';
import type { Db } from '../server/db.ts';
import { handleRates, saveRates } from '../server/rates.ts';
import { database } from './database.ts';

// Invented numbers, near enough to real ones to pass the checks.
const NOW = new Date('2026-12-31T00:30:00Z');
const currencyApi = (usd: Record<string, number>, date = '2026-12-31') => ({ date, usd: { bdt: 125, ...usd } });
const erApi = (rates: Record<string, number>, day = '2026-12-31') =>
  ({ result: 'success', time_last_update_unix: Date.parse(`${day}T00:02:00Z`) / 1000, rates: { BDT: 125.5, ...rates } });

let db: Db;
let asked: { url: string; init?: RequestInit }[];

/** Answers each address with what [answers] holds for it. An address it doesn't hold is down. */
const fake = (answers: Record<string, unknown>) => async (url: string, init?: RequestInit) => {
  asked.push({ url, init });
  const host = new URL(url).host;
  return host in answers ? Response.json(answers[host]) : new Response('down', { status: 503 });
};
const saved = () => db.query<{ day: string; currency: string; taka: number; source: string }>(
  'select day::text as day, currency, taka::float8 as taka, source from public.rates order by day, currency');

beforeEach(async () => {
  ({ db } = await database());
  asked = [];
});

test('a rate is saved when both sources agree, under the day the source names', async () => {
  const got = await saveRates(db, fake({
    'cdn.jsdelivr.net': currencyApi({ eur: 0.94, inr: 90 }),
    'open.er-api.com': erApi({ EUR: 0.95, INR: 70 }),
  }), NOW);
  const rows = await saved();
  assert.deepEqual(rows.map((r) => [r.day, r.currency, r.source]), [['2026-12-31', 'EUR', 'currency-api'], ['2026-12-31', 'USD', 'currency-api']]);
  assert.ok(Math.abs(rows[0]!.taka - 125 / 0.94) < 1e-9);
  assert.ok(got.skipped.includes('INR')); // the two are far apart
});

test('the mirror answers when the first address is down', async () => {
  await saveRates(db, fake({ 'latest.currency-api.pages.dev': currencyApi({}), 'open.er-api.com': erApi({}) }), NOW);
  assert.deepEqual((await saved()).map((r) => r.currency), ['USD']);
});

test('one source alone is trusted only near the last rate', async () => {
  const only = fake({ 'open.er-api.com': erApi({ EUR: 0.94 }) });
  assert.equal((await saveRates(db, only, NOW)).saved, 0); // nothing to compare with yet
  await db.query("insert into public.rates values ('2026-12-30', 'USD', 125, 'test'), ('2026-12-30', 'EUR', 100, 'test')");
  await saveRates(db, only, NOW);
  assert.deepEqual((await saved()).filter((r) => r.day === '2026-12-31').map((r) => [r.currency, r.source]), [['USD', 'er-api']]);
});

test('when every source fails or is stale, nothing is written and yesterday stays', async () => {
  await db.query("insert into public.rates values ('2026-12-30', 'USD', 125, 'test')");
  assert.deepEqual(await saveRates(db, fake({}), NOW), { saved: 0, skipped: [] });
  const stale = fake({ 'cdn.jsdelivr.net': currencyApi({}, '2026-12-20'), 'open.er-api.com': erApi({}, '2026-12-20') });
  assert.equal((await saveRates(db, stale, NOW)).saved, 0);
  const odd = fake({ 'cdn.jsdelivr.net': { date: '2026-12-31', usd: { bdt: -1 } }, 'open.er-api.com': { result: 'error' } });
  assert.equal((await saveRates(db, odd, NOW)).saved, 0);
  assert.equal((await saved()).length, 1);
});

test('an answer over 1 MB is refused', async () => {
  const big = { ...currencyApi({}), padding: 'x'.repeat(1_100_000) };
  await saveRates(db, fake({ 'cdn.jsdelivr.net': big, 'latest.currency-api.pages.dev': big, 'open.er-api.com': erApi({}) }), NOW);
  assert.equal((await saved()).length, 0);
});

test('the requests carry nothing of ours', async () => {
  await saveRates(db, fake({}), NOW);
  assert.equal(asked.length, 3);
  for (const { url, init } of asked) {
    assert.equal(new URL(url).search, '');
    assert.deepEqual(Object.keys(init ?? {}), ['signal']);
  }
});

test('only the schedule, with its own secret, starts the job', async () => {
  await db.query("select vault.create_secret('rates-secret', 'rates_cron'), vault.create_secret('gmail-secret', 'gmail_cron')");
  const call = (secret: string, method = 'POST') => handleRates(new Request('https://x.example/rates', { method, headers: { 'x-cron-secret': secret } }), db, fake({}));
  assert.equal((await call('')).status, 403);
  assert.equal((await call('gmail-secret')).status, 403);
  assert.equal((await call('rates-secret', 'GET')).status, 403);
  assert.equal((await call('rates-secret')).status, 200);
  assert.equal(asked.length, 3);
});
