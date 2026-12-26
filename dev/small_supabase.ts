/**
 * A stand-in for Supabase on this machine, for the app's own tests: the real tables and rules, with nothing online.
 * It understands only the few requests the app makes.
 *
 *   node --experimental-strip-types dev/small_supabase.ts 8765
 */
import { createServer } from 'node:http';
import { ANN, database } from '../test/database.ts';

const { db } = await database();
const name = (text: string) => {
  if (!/^[a-z_]+$/.test(text)) throw new Error('Not a name.');
  return text;
};

/** Runs as Ann, so the tables' own rules decide. */
const asAnn = <T>(sql: string, params: unknown[] = []) => db.transaction(async (tx) => {
  await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [ANN]);
  await tx.query('set local role authenticated');
  return await tx.query<T>(sql, params);
});

async function rows(table: string, query: URLSearchParams) {
  const where: string[] = [], params: unknown[] = [];
  let order = '1';
  for (const [key, value] of query) {
    if (key === 'order') order = value.split(',').map((part) => {
      const [column, ...how] = part.split('.');
      return `${name(column!)}${how.includes('desc') ? ' desc' : ''}${how.includes('nullslast') ? ' nulls last' : ''}`;
    }).join(', ');
    else if (value === 'is.null') where.push(`t.${name(key)} is null`);
  }
  const columns = table === 'entry_messages'
    ? "t.entry_id, (select jsonb_build_object('channel', m.channel, 'received_at', m.received_at) from public.messages m where m.id = t.message_id) as messages"
    : query.get('select')!.split(',').map((c) => (c === '*' ? 't.*' : `t.${name(c)}`)).join(', ');
  // The database writes the JSON itself, so days and times look the way Supabase sends them.
  const found = await asAnn<{ row: unknown }>(
    `select to_jsonb(r) as row from (select ${columns} from public.${name(table)} t ${where.length ? `where ${where.join(' and ')}` : ''}
     order by ${order} limit ${Number(query.get('limit') ?? 1000)} offset ${Number(query.get('offset') ?? 0)}) r`, params);
  return found.map((r) => r.row);
}

createServer(async (req, res) => {
  const url = new URL(req.url!, 'http://localhost');
  let body = '';
  for await (const part of req) body += part;
  let answer: unknown = {}, status = 200;
  try {
    const [, , , table] = url.pathname.split('/');
    if (url.pathname === '/rest/v1/rpc/save_changes') await asAnn('select public.save_changes($1::text::jsonb)', [JSON.stringify(JSON.parse(body).changes)]);
    else if (url.pathname.startsWith('/rest/v1/')) answer = await rows(table!, url.searchParams);
    else if (url.pathname === '/functions/v1/gmail/status') answer = { connection: null };
    else if (url.pathname === '/auth/v1/token') answer = { access_token: 'short', refresh_token: 'long', expires_in: 3600 };
    // Only here: puts rows in that a real server would have made from messages.
    else if (url.pathname === '/test/sql') answer = await db.query(JSON.parse(body).sql);
  } catch (error) {
    status = 400;
    answer = { code: String(error) };
  }
  res.writeHead(status, { 'content-type': 'application/json' }).end(JSON.stringify(answer));
}).listen(Number(process.argv[2]), '127.0.0.1', () => console.log('ready'));
