/**
 * Counts the rows of every table, for the move (docs/live-system.md, step 4). Only counts leave the database, never rows.
 *
 *   node dev/count_rows.ts sql                  prints one read-only query that gives every table's count as JSON
 *   node dev/count_rows.ts compare a.json b.json  says which counts differ, and fails when any does
 *
 * Save the query's JSON answer in a file, once for the live project and once for the restored backup, and compare.
 */
import { readFileSync } from 'node:fs';

/** Every table in `public`, with its count, as one JSON object. New tables are counted without a change here. */
export const COUNTS_SQL = `select json_object_agg(table_name, (xpath('/row/n/text()', query_to_xml(
  format('select count(*) as n from public.%I', table_name), false, true, '')))[1]::text::bigint order by table_name) as counts
from information_schema.tables where table_schema = 'public' and table_type = 'BASE TABLE';`;

export type Counts = Record<string, number>;

/** Takes the JSON object from the query's answer, also when the answer wraps it in rows or columns. */
export function readCounts(text: string): Counts {
  const found = /\{[^{}]*\}/.exec(text.replaceAll('\\"', '"'));
  if (!found) throw new Error('No counts found. Save the JSON the query gave.');
  return JSON.parse(found[0]) as Counts;
}

/** One line for each table whose count isn't the same in both. */
export function differences(a: Counts, b: Counts): string[] {
  const tables = [...new Set([...Object.keys(a), ...Object.keys(b)])].sort();
  return tables.filter((t) => a[t] !== b[t]).map((t) => `${t}: ${a[t] ?? 'missing'} and ${b[t] ?? 'missing'}`);
}

if (import.meta.main) {
  const [what, first, second] = process.argv.slice(2);
  if (what === 'sql') {
    console.log(COUNTS_SQL);
  } else if (what === 'compare' && first && second) {
    const lines = differences(readCounts(readFileSync(first, 'utf8')), readCounts(readFileSync(second, 'utf8')));
    console.log(lines.length ? lines.join('\n') : 'Every table has the same count.');
    process.exitCode = lines.length ? 1 : 0;
  } else {
    console.log('node dev/count_rows.ts sql | compare <a.json> <b.json>');
    process.exitCode = 2;
  }
}
