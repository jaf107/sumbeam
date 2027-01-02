// One person must never reach another's records. Every table is checked, and a new table fails until it is added here.
import assert from 'node:assert/strict';
import { before, test } from 'node:test';
import type { PGlite } from '@electric-sql/pglite';
import { ANN, BEN, database } from './database.ts';

let pg: PGlite;
let tables: string[];

/** Ids of the sample rows. The same row for Ann and Ben differs only in its last digits. */
const id = (who: string, n: number) => `${n.toString().padStart(8, '0')}${who.slice(8)}`;

/** One row in every table for one person. */
const rows = (who: string): Record<string, string> => ({
  accounts: `(id, user_id, name, type) values ('${id(who, 1)}', '${who}', 'Bank', 'bank')`,
  categories: `(id, user_id, name) values ('${id(who, 2)}', '${who}', 'Food')`,
  messages: `(id, user_id, channel, sender, external_id, received_at, body) values ('${id(who, 3)}', '${who}', 'email', 'bank', 'x', now(), 'secret')`,
  readings: `(message_id, user_id, result, reader_version) values ('${id(who, 3)}', '${who}', '{}', 1)`,
  entries: `(id, user_id, kind, amount_minor, happened_at, source) values ('${id(who, 4)}', '${who}', 'spend', 100, now(), 'manual')`,
  entry_messages: `(user_id, entry_id, message_id) values ('${who}', '${id(who, 4)}', '${id(who, 3)}')`,
  entry_categories: `(user_id, entry_id, category_id, amount_minor) values ('${who}', '${id(who, 4)}', '${id(who, 2)}', 100)`,
  corrections: `(user_id, entry_id) values ('${who}', '${id(who, 4)}')`,
  questions: `(user_id, type, key, detail) values ('${who}', 'unclear', 'k', '{}')`,
  balances: `(user_id, account_id, amount_minor, confirmed_at) values ('${who}', '${id(who, 1)}', 100, now())`,
  shops: `(user_id, name, category_id) values ('${who}', 'SHOP', '${id(who, 2)}')`,
  investments: `(id, user_id, name) values ('${id(who, 5)}', '${who}', 'Fund')`,
  investment_moves: `(user_id, investment_id, type, amount_minor, moved_on, entry_id) values ('${who}', '${id(who, 5)}', 'put_in', 100, now(), '${id(who, 4)}')`,
  investment_values: `(user_id, investment_id, checked_on, amount_minor) values ('${who}', '${id(who, 5)}', now(), 100)`,
  expected: `(id, user_id, name, direction, account_id) values ('${id(who, 6)}', '${who}', 'Salary', 'in', '${id(who, 1)}')`,
  expected_times: `(user_id, expected_id, due_on, entry_id) values ('${who}', '${id(who, 6)}', now(), '${id(who, 4)}')`,
  card_bills: `(user_id, card_id, billed_on, message_id) values ('${who}', '${id(who, 1)}', now(), '${id(who, 3)}')`,
  card_statements: `(user_id, card_id, message_id, billed_on, pdf) values ('${who}', '${id(who, 1)}', '${id(who, 3)}', now(), 'pdf')`,
  card_fee_rules: `(user_id, card_id, target) values ('${who}', '${id(who, 1)}', 'purchases')`,
  card_fee_years: `(user_id, card_id) values ('${who}', '${id(who, 1)}')`,
  card_fee_choices: `(user_id, entry_id, counts) values ('${who}', '${id(who, 4)}', true)`,
  settings: `(user_id) values ('${who}')`,
  devices: `(user_id, name, platform, session_id) values ('${who}', 'Phone', 'iphone', '${id(who, 7)}')`,
  gmail_connections: `(user_id, email, token_secret_id) values ('${who}', 'a@example.com', '${id(who, 8)}')`,
  sms_keys: `(user_id, fingerprint) values ('${who}', '${who}')`,
  device_gmail_keys: `(user_id, token_hash) values ('${who}', '${who}')`,
  gmail_states: `(user_id, state, expires_at) values ('${who}', '${who}', now())`,
  locked_changes: `(user_id, device_id, box, key_check) values ('${who}', '${id(who, 9)}', 'locked', 'check')`,
  locked_keys: `(user_id, locked, key_check) values ('${who}', '{}', 'check')`,
  device_handoffs: `(id, user_id, box) values ('${id(who, 10)}', '${who}', 'locked')`,
  moved_off_server: `(user_id) values ('${who}')`,
});

const serverOnly = ['device_gmail_keys', 'gmail_connections', 'gmail_states', 'moved_off_server', 'sms_keys'];
/** Public numbers with nothing about any person, which everyone reads, also with no sign-in. Only the server writes them. */
const shared = ['rates'];

/** Runs one statement as the app would for this person, and undoes it. */
async function as(who: string | null, sql: string, isGuest = false): Promise<{ rows: any[]; changed: number } | 'refused'> {
  await pg.exec('begin');
  try {
    await pg.exec(`set local role ${who ? 'authenticated' : 'anon'}; set local request.jwt.claim.sub = '${who ?? ''}';
      set local request.jwt.claims = '${JSON.stringify({ sub: who, is_anonymous: isGuest })}'`);
    const result = await pg.query(sql);
    return { rows: result.rows as any[], changed: result.affectedRows ?? 0 };
  } catch (error) {
    // Only a refusal counts. Anything else is a mistake in this test.
    if (/permission denied|row-level security|foreign key|another data key/.test((error as Error).message)) return 'refused';
    throw error;
  } finally {
    await pg.exec('rollback');
  }
}

before(async () => {
  ({ pg } = await database());
  for (const who of [ANN, BEN]) for (const [table, row] of Object.entries(rows(who))) await pg.exec(`insert into public.${table} ${row}`);
  tables = (await pg.query<{ name: string }>("select tablename as name from pg_tables where schemaname = 'public'")).rows.map((r) => r.name)
    .filter((name) => !shared.includes(name));
  await pg.exec("insert into public.rates values ('2026-12-30', 'USD', 125, 'test')");
});

test('every table has a sample row here and is locked', async () => {
  assert.deepEqual([...tables].sort(), Object.keys(rows(ANN)).sort());
  const open = await pg.query("select tablename from pg_tables where schemaname = 'public' and not rowsecurity");
  assert.deepEqual(open.rows, []);
});

test('a person sees their own rows and nobody else’s', async () => {
  for (const table of [...tables, 'shown_entries']) {
    const seen = await as(BEN, `select user_id from public.${table}`);
    if (serverOnly.includes(table)) assert.equal(seen, 'refused', table);
    else assert.deepEqual(seen === 'refused' ? seen : seen.rows, [{ user_id: BEN }], table);
  }
});

test('someone who is not signed in sees nothing', async () => {
  for (const table of [...tables, 'shown_entries']) assert.equal(await as(null, `select 1 from public.${table}`), 'refused', table);
});

test('nobody can change, delete or take over another person’s rows', async () => {
  const untouched = (result: Awaited<ReturnType<typeof as>>) => result === 'refused' || result.changed === 0;
  for (const table of tables) {
    assert.ok(untouched(await as(BEN, `update public.${table} set user_id = user_id where user_id = '${ANN}'`)), `update ${table}`);
    assert.ok(untouched(await as(BEN, `delete from public.${table} where user_id = '${ANN}'`)), `delete ${table}`);
    assert.equal(await as(ANN, `update public.${table} set user_id = '${BEN}'`), 'refused', `give away ${table}`);
  }
});

test('nobody can add a row in another person’s name', async () => {
  for (const table of tables) assert.equal(await as(BEN, `insert into public.${table} ${rows(ANN)[table]}`), 'refused', table);
});

test('the day’s rates are read by everyone, and changed by nobody', async () => {
  for (const who of [BEN, null]) assert.deepEqual(await as(who, 'select currency from public.rates'), { rows: [{ currency: 'USD' }], changed: 0 });
  for (const who of [BEN, null]) {
    assert.equal(await as(who, "insert into public.rates values ('2026-12-31', 'USD', 1, 'me')"), 'refused');
    assert.equal(await as(who, 'update public.rates set taka = 1'), 'refused');
    assert.equal(await as(who, 'delete from public.rates'), 'refused');
    assert.equal(await as(who, 'truncate public.rates'), 'refused');
  }
});

test('a guest’s anonymous sign-in reaches no table, not even rows in its own name', async () => {
  for (const table of [...tables, 'shown_entries']) {
    const seen = await as(BEN, `select 1 from public.${table}`, true);
    assert.ok(seen === 'refused' || seen.rows.length === 0, table);
  }
  for (const table of tables) assert.equal(await as(BEN, `insert into public.${table} ${rows(BEN)[table]}`, true), 'refused', table);
  const open = await pg.query(`select tablename from pg_tables t where schemaname = 'public' and not exists (
    select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = t.tablename and p.policyname = 'no_guests')`);
  assert.deepEqual(open.rows, [], 'a new table needs the no_guests policy');
});

test('nobody can point their own row at another person’s record', async () => {
  const links: Record<string, string> = {
    balances: `(account_id, amount_minor, confirmed_at) values ('${id(ANN, 1)}', 1, now())`,
    entries: `(kind, amount_minor, happened_at, source, from_account) values ('spend', 1, now(), 'manual', '${id(ANN, 1)}')`,
    entry_categories: `(entry_id, category_id, amount_minor) values ('${id(ANN, 4)}', '${id(BEN, 2)}', 1)`,
    shops: `(name, category_id) values ('NEW', '${id(ANN, 2)}')`,
    investment_values: `(investment_id, checked_on, amount_minor) values ('${id(ANN, 5)}', '2026-01-01', 1)`,
    investment_moves: `(investment_id, type, amount_minor, moved_on, entry_id) values ('${id(BEN, 5)}', 'put_in', 1, now(), '${id(ANN, 4)}')`,
    expected: `(name, direction, account_id) values ('x', 'in', '${id(ANN, 1)}')`,
    expected_times: `(expected_id, due_on) values ('${id(ANN, 6)}', '2026-01-01')`,
    card_bills: `(card_id, billed_on) values ('${id(ANN, 1)}', '2026-01-01')`,
    card_fee_rules: `(card_id, target) values ('${id(ANN, 1)}', 'points')`,
    card_fee_years: `(card_id, starts_on) values ('${id(ANN, 1)}', '2026-01-01')`,
  };
  for (const [table, row] of Object.entries(links)) assert.equal(await as(BEN, `insert into public.${table} ${row}`), 'refused', table);
  assert.equal(await as(BEN, `update public.corrections set from_account = '${id(ANN, 1)}'`), 'refused');
});

test('a locked change is never edited, not even by its owner', async () => {
  assert.equal(await as(ANN, "update public.locked_changes set box = 'other'"), 'refused');
});

test('a device can lock the data key again, but never replace it with another or delete what sync keeps', async () => {
  assert.notEqual(await as(ANN, `update public.locked_keys set locked = '{"way":"paper"}'`), 'refused');
  assert.equal(await as(ANN, "update public.locked_keys set key_check = 'another'"), 'refused');
  assert.equal(await as(ANN, 'update public.locked_keys set key_check = null'), 'refused');
  await pg.exec(`update public.locked_keys set delete_check = 'mine' where user_id = '${ANN}'`);
  assert.equal(await as(ANN, "update public.locked_keys set delete_check = 'another'"), 'refused');
  for (const table of ['locked_keys', 'locked_changes']) assert.equal(await as(ANN, `delete from public.${table}`), 'refused', table);
  await assert.rejects(as(ANN, "insert into public.locked_changes (device_id, box) values (gen_random_uuid(), 'x')"), /check constraint/);
});

test('the app can’t open message text or change what was read', async () => {
  assert.equal(await as(ANN, 'select body from public.messages'), 'refused');
  for (const table of ['messages', 'readings', 'entries', 'balances', 'entry_messages']) {
    assert.equal(await as(ANN, `update public.${table} set user_id = user_id`), 'refused', table);
    if (table !== 'balances') assert.equal(await as(ANN, `delete from public.${table}`), 'refused', table);
  }
  // An amount the person typed can be taken back. What a bank said, and what someone else typed, stays.
  await pg.query("update public.balances set source = 'message' where user_id = $1", [ANN]);
  await as(ANN, 'delete from public.balances');
  assert.equal((await pg.query('select 1 from public.balances')).rows.length, 2);
  const entry = (source: string) => `insert into public.entries (kind, amount_minor, happened_at, source) values ('spend', 1, now(), '${source}')`;
  assert.equal(await as(ANN, entry('message')), 'refused');
  assert.notEqual(await as(ANN, entry('manual')), 'refused');
});

test('the Halal or Regular choice can’t be saved without consent', async () => {
  await assert.rejects(as(ANN, "update public.settings set money_style = 'halal'"), /check constraint/);
  assert.notEqual(await as(ANN, "update public.settings set money_style = 'halal', money_style_consent_at = now()"), 'refused');
});

test('a sign-in may delete only the rows the app deletes itself, so a stolen one can’t empty the account', async () => {
  const rows = await pg.query<{ name: string }>(`select table_name as name from information_schema.role_table_grants
    where grantee = 'authenticated' and table_schema = 'public' and privilege_type = 'DELETE' order by 1`);
  // What `Change.delete` in `app/lib/saving/` and `real_server.dart` delete. A new table is closed unless it is added here.
  assert.deepEqual(rows.rows.map((row) => row.name), ['balances', 'card_fee_choices', 'card_fee_rules', 'card_fee_years',
    'device_handoffs', 'entry_categories', 'investment_moves', 'investment_values', 'shops']);
  for (const table of ['accounts', 'settings', 'corrections', 'investments']) assert.equal(await as(ANN, `delete from public.${table}`), 'refused', table);
});

test('a deleted entry gets the database’s own time, so a sign-in can’t have it erased at once', async () => {
  const fresh = "returning deleted_at > now() - interval '1 minute' as fresh";
  assert.deepEqual((await as(ANN, `update public.corrections set deleted_at = '2000-01-01' ${fresh}`) as any).rows, [{ fresh: true }]);
  assert.deepEqual((await as(ANN, `update public.corrections set deleted_at = null ${fresh}`) as any).rows, [{ fresh: null }]);
  // Our server's own writes stay as written.
  assert.deepEqual((await pg.query(`update public.corrections set deleted_at = '2000-01-01' where user_id = '${ANN}' ${fresh}`)).rows, [{ fresh: false }]);
});

test('a category with entries can’t be deleted by accident', async () => {
  assert.equal(await as(ANN, 'delete from public.categories'), 'refused');
});

test('deleting an account removes everything, and leaves the other person alone', async () => {
  await pg.query('delete from auth.users where id = $1', [ANN]);
  for (const table of tables) {
    const { rows } = await pg.query(`select distinct user_id from public.${table}`);
    assert.deepEqual(rows, [{ user_id: BEN }], table);
  }
});

test('the app can’t run the functions that work behind the locks', async () => {
  const { rows } = await pg.query<{ name: string }>(`select p.proname as name from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where p.prosecdef and n.nspname in ('public', 'private')
      and (has_schema_privilege('authenticated', n.oid, 'usage') or has_schema_privilege('anon', n.oid, 'usage'))`);
  assert.deepEqual(rows, []);
});
