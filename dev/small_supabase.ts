/**
 * A stand-in for Supabase on this machine, for the app's own tests: the real tables, rules and functions, with nothing
 * online. There is one person, Ann. Her sign-in code is always 123456, and her Gmail is invented.
 *
 *   node dev/small_supabase.ts [port]
 *
 * Without a port it takes a free one. It prints `ready <port>` once it answers.
 */
import { createHash } from 'node:crypto';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import { handleAccount } from '../server/account.ts';
import { google } from '../server/google.ts';
import { handle } from '../server/routes.ts';
import { seal } from '../server/seal.ts';
import { handleSms } from '../server/sms.ts';
import { fromOurApp } from '../server/web.ts';
import { ANN, database } from '../test/database.ts';
import { FakeGoogle } from '../test/fake_google.ts';
import { cardPurchase, type Sample } from '../test/samples.ts';

const app = process.argv[3] ?? 'http://127.0.0.1:8766';
const server = createServer();
await new Promise<void>((done) => server.listen(Number(process.argv[2] ?? 0), '127.0.0.1', done));
const port = (server.address() as AddressInfo).port;
const here = `http://127.0.0.1:${port}`;
const { db } = await database();

/** Two purchases a day on the same card, up to today. Each one takes its amount off the limit the bank prints. */
let limit = 90_000;
const fake = new FakeGoogle();
fake.mails = Array.from({ length: 150 }, (_, i): Sample => {
  const at = new Date(Date.now() - (75 - i / 2) * 86_400_000).toISOString();
  limit -= 100 + i;
  return cardPurchase(at, `SHOP ${i % 7}`, `${100 + i}.00`, at.slice(0, 10), `${limit}.00`);
});

/** Like Google's limit per minute, only faster: the first emails use it up, and it comes back a moment later. */
fake.allowance = 70;
setInterval(() => { fake.allowance = 70; }, 100).unref();

/** Two sign-ins: the one asking, and a Mac from last week. */
const thisOne = '00000000-0000-4000-8000-0000000000a1';
await db.query(`insert into auth.sessions (id, user_id, user_agent, created_at) values
  ('${thisOne}', '${ANN}', 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X)', now()),
  ('00000000-0000-4000-8000-0000000000a2', '${ANN}', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)', now() - interval '7 days')`);
/** Like Supabase's, the key says how the sign-in began, and when (`amr`). Each checked email code gives a new key. */
const keyFor = (method: string) => `made.${Buffer.from(JSON.stringify({ session_id: thisOne, amr: [{ method, timestamp: Math.floor(Date.now() / 1000) - 3600 * (method === 'otp' ? 0 : 1) }] })).toString('base64url')}.up`;
const signIn = { access_token: keyFor('oauth'), refresh_token: 'long', expires_in: 3600 };
const byEmail = { provider: 'email', identity_id: 'by-email', created_at: '2026-01-01T00:00:00Z', identity_data: { email: 'ann@example.com' } };
const person = { id: ANN, email: 'ann@example.com', created_at: byEmail.created_at, identities: [byEmail] };
/** The fingerprint of the secret that the app kept when it left for Google's page. This Google always says yes. */
let fingerprint = '';
const byCode = new Set<string>();
const user = async (req: Request) => {
  const key = req.headers.get('authorization')?.replace(/^Bearer /, '') ?? '';
  return key === signIn.access_token || byCode.has(key) ? ANN : undefined;
};
const env = {
  db, user, seal: await seal(Buffer.alloc(32, 7).toString('base64')), appUrl: app,
  google: google({ clientId: 'id', clientSecret: 'secret', redirectUri: `${here}/functions/v1/gmail/callback`, fetch: fake.fetch }),
};

async function answer(req: Request): Promise<Response> {
  const url = new URL(req.url);
  const [, part, , table] = url.pathname.split('/');
  if (part === 'functions') {
    const work = table === 'gmail' ? handle : table === 'sms' ? handleSms : handleAccount;
    return await fromOurApp(req, [app], () => work(req, env));
  }
  if (part === 'auth') return await auth(url.pathname, req);
  if (part === 'test') { // only here, for the rows a test needs
    const { sql } = await req.json() as { sql: string };
    return Response.json(await db.query(sql));
  }
  if (!await user(req)) return Response.json({ code: 'not_signed_in' }, { status: 401 });
  if (url.pathname.endsWith('/rpc/save_changes')) {
    const { changes } = await req.json() as { changes: unknown };
    await asAnn('select public.save_changes($1::text::jsonb)', [JSON.stringify(changes)]);
    return new Response(null, { status: 204 });
  }
  if (req.method === 'GET') return Response.json(await rows(table!, url.searchParams));
  return await write(req, name(table!), url.searchParams);
}

async function auth(path: string, req: Request): Promise<Response> {
  const query = new URL(req.url).searchParams;
  if (path.endsWith('/settings')) return Response.json({ external: { email: true, google: true, apple: false } });
  if (path.endsWith('/authorize')) {
    if (path.includes('/identities/') && query.has('skip_http_redirect')) {
      if (!await user(req)) return Response.json({ error_code: 'no_authorization' }, { status: 401 });
      query.delete('skip_http_redirect');
      return Response.json({ url: `${here}/auth/v1/authorize?${query}` });
    }
    fingerprint = query.get('code_challenge')!;
    if (!person.identities.some((way) => way.provider === 'google')) {
      person.identities.push({ ...byEmail, provider: 'google', identity_id: 'by-google', created_at: new Date().toISOString() });
    }
    return new Response(null, { status: 302, headers: { location: `${app}/?code=from-google` } });
  }
  if (path.endsWith('/token') && query.get('grant_type') === 'pkce') {
    const { auth_code, code_verifier } = await req.json() as { auth_code: string; code_verifier: string };
    const isOurs = createHash('sha256').update(code_verifier).digest('base64url') === fingerprint;
    fingerprint = '';
    return isOurs && auth_code === 'from-google'
      ? Response.json({ ...signIn, user: person }) : Response.json({ error_code: 'bad_code_verifier' }, { status: 400 });
  }
  if (path.endsWith('/identities/by-google') && req.method === 'DELETE') {
    person.identities = person.identities.filter((way) => way.provider !== 'google');
    return Response.json({});
  }
  if (path.endsWith('/token')) return Response.json(signIn);
  if (path.endsWith('/user')) return Response.json(person);
  if (!path.endsWith('/verify')) return Response.json({});
  const { token } = await req.json() as { token: string };
  if (token !== '123456') return Response.json({ error_code: 'otp_expired' }, { status: 403 });
  const fresh = { ...signIn, access_token: keyFor('otp') };
  byCode.add(fresh.access_token);
  return Response.json(fresh);
}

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

/** Adds rows (POST), adds or replaces one found by the filter (PUT), or takes rows away (DELETE), as Ann. */
async function write(req: Request, table: string, query: URLSearchParams): Promise<Response> {
  const { where, params } = filters(query);
  if (req.method === 'DELETE') {
    await asAnn(`delete from public.${table} t where ${where.join(' and ')}`, params);
    return new Response(null, { status: 204 });
  }
  const body = await req.json() as Record<string, unknown> | Record<string, unknown>[];
  const given = Array.isArray(body) ? body : [body];
  if (given.length === 0) return new Response(null, { status: 201 });
  const keys = Object.keys(given[0]!).map(name);
  const replace = req.method === 'PUT'
    ? ` on conflict (${[...query.keys()].map(name).join(', ')}) do update set ${keys.map((c) => `${c} = excluded.${c}`).join(', ')}`
    : '';
  await asAnn(`insert into public.${table} (${keys.join(', ')}) select ${keys.join(', ')}
    from jsonb_populate_recordset(null::public.${table}, $1::text::jsonb)${replace}`, [JSON.stringify(given)]);
  return new Response(null, { status: 201 });
}

/** The filters the app uses: `eq.`, `neq.`, `gte.` and `is.null`. */
function filters(query: URLSearchParams) {
  const where = ['true'], params: unknown[] = [];
  for (const [key, value] of query) {
    if (['select', 'order', 'limit', 'offset'].includes(key)) continue;
    const test = /^(n?eq|gte)\.(.*)$/.exec(value);
    if (value === 'is.null') where.push(`t.${name(key)} is null`);
    else if (test?.[1] === 'gte') where.push(`t.${name(key)} >= $${params.push(test[2])}`);
    else if (test) where.push(`t.${name(key)}::text ${test[1] === 'neq' ? '<>' : '='} $${params.push(test[2])}`);
  }
  return { where, params };
}

/** Understands only the few ways in which the app asks for rows. */
async function rows(table: string, query: URLSearchParams) {
  const { where, params } = filters(query);
  let order = '1';
  for (const [key, value] of query) {
    if (key === 'order') order = value.split(',').map((part) => {
      const [column, ...how] = part.split('.');
      return `t.${name(column!)}${how.includes('desc') ? ' desc' : ''}${how.includes('nullslast') ? ' nulls last' : ''}`;
    }).join(', ');
  }
  const select = query.get('select')!;
  const columns = select.includes('(')
    ? "t.entry_id, t.message_id, t.tails, (select jsonb_build_object('channel', m.channel, 'received_at', m.received_at) from public.messages m where m.id = t.message_id) as messages"
    : select.split(',').map((c) => (c === '*' ? 't.*' : `t.${name(c)}`)).join(', ');
  // The database writes the JSON itself, so days and times look the way Supabase sends them.
  const found = await asAnn<{ row: unknown }>(
    `select to_jsonb(r) as row from (select ${columns} from public.${name(table)} t where ${where.join(' and ')}
     order by ${order} limit ${Number(query.get('limit') ?? 1000)} offset ${Number(query.get('offset') ?? 0)}) r`, params);
  return found.map((r) => r.row);
}

/** Supabase itself lets any site ask, because it answers nothing without a sign-in. Our functions decide for themselves. */
const anySite = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, apikey, content-type', 'access-control-allow-methods': '*' };

server.on('request', async (req, res) => {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  const isFunction = req.url!.startsWith('/functions/');
  const isBare = req.method === 'GET' || req.method === 'OPTIONS';
  const request = new Request(here + req.url, {
    method: req.method!, headers: req.headers as Record<string, string>, ...(!isBare && { body: Buffer.concat(chunks) }),
  });
  const response = !isFunction && req.method === 'OPTIONS'
    ? new Response(null, { status: 204 })
    : await answer(request).catch((error: unknown) => Response.json({ code: String(error) }, { status: 400 }));
  res.writeHead(response.status, { ...Object.fromEntries(response.headers), ...(!isFunction && anySite) });
  res.end(Buffer.from(await response.arrayBuffer()));
});
console.log(`ready ${port}`);
