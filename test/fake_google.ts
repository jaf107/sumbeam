import { SCOPE } from '../server/google.ts';
import type { Sample } from './samples.ts';

/** Behaves like Google: codes work once, listings are newest first, and access can be withdrawn. */
export class FakeGoogle {
  mails: Sample[] = [];
  fetched: string[] = [];
  scope = SCOPE;
  withdrawn = false;
  broken = false;
  /** How many more emails can be read this minute. */
  allowance = Infinity;
  revoked: string[] = [];
  /** What a sender calls itself, by address. */
  names: Record<string, string> = {};
  codes = new Set(['good-code']);

  fetch = (async (input: string, init?: RequestInit) => {
    const url = new URL(input);
    const body = new URLSearchParams(String(init?.body ?? ''));
    if (url.pathname === '/token') {
      if (body.get('grant_type') === 'authorization_code') {
        return this.codes.delete(body.get('code')!) ? Response.json({ access_token: 'access', refresh_token: 'refresh-1', scope: this.scope }) : Response.json({ error: 'invalid_grant' }, { status: 400 });
      }
      return this.withdrawn ? Response.json({ error: 'invalid_grant' }, { status: 400 }) : Response.json({ access_token: 'access', expires_in: 3599 });
    }
    if (url.pathname === '/revoke') { this.revoked.push(body.get('token')!); return new Response('{}'); }
    if (url.pathname.endsWith('/profile')) return Response.json({ emailAddress: 'ann@example.com' });
    const id = /messages\/(.+)$/.exec(url.pathname)?.[1];
    if (id) {
      if (this.broken) return new Response('', { status: 400 });
      if (this.allowance <= 0) return Response.json({ error: { code: 403, errors: [{ domain: 'usageLimits', reason: 'rateLimitExceeded' }] } }, { status: 403 });
      this.allowance--;
      this.fetched.push(id);
      const m = this.mails.find((x) => x.id === id);
      if (!m) return new Response('', { status: 404 });
      // A sender of 'me' is the person's own Shortcut, which sends an SMS on as an email.
      const own = m.sender === 'me';
      if (url.searchParams.get('format') === 'metadata') return Response.json({ id, payload: { headers: [{ name: 'Message-ID', value: `<${id}@mail.example>` }] } });
      return Response.json({
        id, internalDate: String(Date.parse(m.receivedAt)), labelIds: own ? ['SENT'] : ['INBOX'],
        payload: {
          mimeType: 'text/plain',
          headers: own ? [{ name: 'Subject', value: 'Sumbeam SMS' }] : [{ name: 'From', value: `"${this.names[m.sender] ?? 'Bank'}" <${m.sender}>` }],
          body: { data: Buffer.from(m.text).toString('base64url') },
        },
      });
    }
    const query = url.searchParams.get('q')!;
    const after = Number(/after:(\d+)/.exec(query)![1]) * 1000;
    const before = Number(/before:(\d+)/.exec(query)?.[1] ?? Infinity) * 1000;
    // Words in braces: an email needs at least one whole word of each group, as in Gmail.
    const groups = [...query.matchAll(/\{(.+?)\}/g)].map((g) => g[1]!.toLowerCase().split(' '));
    const found = (m: Sample) => {
      if (m.sender === 'me') return query.includes('OR (in:sent subject:"Sumbeam SMS")');
      const words = new Set(m.text.toLowerCase().match(/৳|[a-z]+/g));
      return groups.every((group) => group.some((word) => words.has(word)));
    };
    const hits = this.mails.filter((m) => Date.parse(m.receivedAt) > after && Date.parse(m.receivedAt) < before && found(m)).sort((a, b) => b.receivedAt.localeCompare(a.receivedAt));
    const start = Number(url.searchParams.get('pageToken') ?? 0);
    return Response.json({ messages: hits.slice(start, start + 60).map(({ id }) => ({ id })), ...(hits.length > start + 60 && { nextPageToken: String(start + 60) }) });
  }) as typeof fetch;
}
