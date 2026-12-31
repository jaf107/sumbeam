import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { database } from './database.ts';

// The device keeps the same tables as the database. `app/lib/local/columns.dart` says what each one holds, and this
// test makes it from the migrations. After a new migration, run `UPDATE=1 node --test test/device_columns.test.ts`.
const FILE = new URL('../app/lib/local/columns.dart', import.meta.url);

/** What the database fills in by itself, in the words `columns.dart` uses. */
function fill(sql: string | null): string | null {
  if (sql === null) return null;
  if (sql === 'gen_random_uuid()') return 'id';
  if (sql === 'auth.uid()') return 'person';
  if (sql === 'now()') return 'now';
  if (sql === 'CURRENT_DATE') return 'today';
  if (sql === 'true' || sql === 'false' || /^-?\d+$/.test(sql)) return sql;
  const text = /^'(.*)'::([a-z ]+)(\[\])?$/s.exec(sql);
  if (!text) return 'unknown'; // worked out by the server only, such as when Gmail reading starts
  const [, value, type, isList] = text as unknown as [string, string, string, string | undefined];
  if (isList) return JSON.stringify(value === '{}' ? [] : value.slice(1, -1).split(','));
  if (type === 'jsonb') return value;
  return JSON.stringify(value);
}

async function columnsDart(): Promise<string> {
  const { db } = await database();
  const columns = await db.query<{ table_name: string; column_name: string; column_default: string | null }>(
    `select c.table_name, c.column_name, c.column_default from information_schema.columns c
     join information_schema.tables t on t.table_schema = c.table_schema and t.table_name = c.table_name and t.table_type = 'BASE TABLE'
     where c.table_schema = 'public' order by c.table_name, c.ordinal_position`);
  const keys = await db.query<{ table_name: string; columns: string[] }>(
    `select c.conrelid::regclass::text as table_name, array(select a.attname from unnest(c.conkey) with ordinality k(n, i)
       join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.n order by k.i)::text[] as columns
     from pg_constraint c where c.contype in ('p', 'u') and c.connamespace = 'public'::regnamespace order by 1, c.conname`);
  const links = await db.query<{ table_name: string; column_name: string; target: string; action: string }>(
    `select c.conrelid::regclass::text as table_name, a.attname as column_name, c.confrelid::regclass::text as target, c.confdeltype as action
     from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any (c.conkey) and a.attname <> 'user_id'
     where c.contype = 'f' and c.connamespace = 'public'::regnamespace and (select relnamespace from pg_class where oid = c.confrelid) = 'public'::regnamespace order by 1, 2`);
  const name = (table: string) => table.replace(/^public\./, '');
  // The locked boxes of sync, the hashes of device Gmail keys and who moved stay on our server. The device never keeps them as tables.
  const serverOnly = ['device_handoffs', 'device_gmail_keys', 'moved_off_server'];
  const tables = [...new Set(columns.map((c) => c.table_name))].filter((t) => !t.startsWith('locked_') && !serverOnly.includes(t));
  const lines = [
    '// Made by test/device_columns.test.ts from the migrations. Don\'t change it by hand.',
    '',
    '/// Each table\'s columns, and what the database fills in when a row leaves one out: `id` is a new id, `person` the',
    '/// person\'s own id, `now` and `today` the time, `unknown` something only the server works out, and any other text is',
    '/// the value as JSON. Null means nothing is filled in.',
    'const columns = <String, Map<String, String?>>{',
    ...tables.map((t) => `  '${t}': {${columns.filter((c) => c.table_name === t).map((c) => `'${c.column_name}': ${dartText(fill(c.column_default))}`).join(', ')}},`),
    '};',
    '',
    '/// Columns whose values may appear only once in a table, together.',
    'const onlyOnce = <String, List<List<String>>>{',
    ...tables.map((t) => `  '${t}': [${keys.filter((k) => name(k.table_name) === t).map((k) => `[${k.columns.map((c) => `'${c}'`).join(', ')}]`).join(', ')}],`),
    '};',
    '',
    '/// A column that names a row of another table. When that row goes, `delete` removes this row too, and `empty`',
    '/// empties the column.',
    'const links = <({String table, String column, String target, String whenGone})>[',
    ...links.filter((l) => l.action === 'c' || l.action === 'n').map((l) =>
      `  (table: '${name(l.table_name)}', column: '${l.column_name}', target: '${name(l.target)}', whenGone: '${l.action === 'c' ? 'delete' : 'empty'}'),`),
    '];',
    '',
  ];
  return lines.join('\n');
}

const dartText = (value: string | null) => (value === null ? 'null' : `'${value.replaceAll('\\', '\\\\').replaceAll("'", "\\'").replaceAll('$', '\\$')}'`);

/** Leaves out what `dart format` changes: spaces, line breaks and commas before a closing bracket. */
const content = (dart: string) => dart.replace(/\s+/g, '').replace(/,(?=[\]})])/g, '');

test('the device knows every table and column the database has', async () => {
  const made = await columnsDart();
  if (process.env.UPDATE) {
    writeFileSync(FILE, made);
    execFileSync('dart', ['format', '--page-width', '120', fileURLToPath(FILE)]);
  }
  assert.equal(content(readFileSync(FILE, 'utf8')), content(made), 'run UPDATE=1 node --test test/device_columns.test.ts');
});
