import type { GmailMessage } from './reader.ts';

export interface GoogleConfig {
  clientId: string;
  clientSecret: string;
  redirectUri: string;
  /** Replaced in tests. */
  fetch?: typeof fetch;
}

export const SCOPE = 'https://www.googleapis.com/auth/gmail.readonly';

/** Access was removed or expired, so the person has to connect again. */
export class ReconnectNeeded extends Error {}

/** Google gave an answer we can't use. The text is ours and safe to log. */
export class GoogleProblem extends Error {}

/** Too many requests for now. Google allows each person 6,000 units a minute, and reading one full email costs 60. */
export class GoogleLimit extends GoogleProblem {}

/** Gmail finds only the words it is given, so a purchase abroad needs its own currency's code here. */
const MONEY_WORDS = 'BDT Tk Taka ৳ amount USD EUR GBP INR SAR AED QAR KWD OMR BHD SGD MYR THB IDR LKR NPR PKR MVR CNY HKD JPY KRW TRY CAD AUD NZD CHF';
const PAYMENT_WORDS = 'transaction debited credited payment transferred withdrawn purchase spent charged paid sent received deposited';

/**
 * Any message that mentions money and a payment. No bank is named, so a new bank works without a change. Everything
 * this finds is read in memory, and only real transactions are saved. After adding a word, run a migration that empties
 * `synced_to`, as in 20261227020000_search_mail_again.sql, or older mail with that word is never found.
 * The second half finds the SMS that the person's iPhone Shortcut sends on as an email (reader/lib/src/forwarded_sms.dart).
 */
export const MONEY_MAIL = `({${MONEY_WORDS}} {${PAYMENT_WORDS}} -in:sent -in:drafts -in:chats -category:promotions) OR (in:sent subject:"Sumbeam SMS")`;

export function google(config: GoogleConfig) {
  const call = config.fetch ?? fetch;

  async function token(params: Record<string, string>) {
    const res = await call('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ client_id: config.clientId, client_secret: config.clientSecret, ...params }),
    });
    const body = await res.json() as { access_token?: string; refresh_token?: string; scope?: string; expires_in?: number; error?: string };
    if (body.error === 'invalid_grant') throw new ReconnectNeeded('Google access has ended.');
    if (!res.ok || !body.access_token) throw new GoogleProblem(`Google sign-in failed (${res.status} ${body.error ?? ''}).`);
    return body as { access_token: string; refresh_token?: string; scope?: string; expires_in?: number };
  }

  async function get<T>(accessToken: string, path: string): Promise<T | undefined> {
    for (let attempt = 0; ; attempt++) {
      const res = await call(`https://gmail.googleapis.com/gmail/v1/users/me/${path}`, { headers: { authorization: `Bearer ${accessToken}` } });
      if (res.ok) return await res.json() as T;
      const why = await reasonOf(res);
      if (res.status === 404) return undefined; // deleted since it was listed
      if (res.status === 401) throw new ReconnectNeeded('Google refused the access token.');
      const problem = `Gmail answered ${res.status} ${why}.`;
      // A minute's worth is used up, so asking again right away can't work.
      if (why === 'rateLimitExceeded' || why === 'userRateLimitExceeded') throw new GoogleLimit(problem);
      if (res.status !== 429 && res.status < 500) throw new GoogleProblem(problem);
      if (attempt === 3) throw res.status === 429 ? new GoogleLimit(problem) : new GoogleProblem(problem);
      await new Promise((r) => setTimeout(r, 500 * 2 ** attempt));
    }
  }

  return {
    consentUrl(state: string): string {
      return 'https://accounts.google.com/o/oauth2/v2/auth?' + new URLSearchParams({
        client_id: config.clientId, redirect_uri: config.redirectUri, response_type: 'code', scope: SCOPE,
        access_type: 'offline', prompt: 'consent', state,
      });
    },
    exchangeCode: (code: string) => token({ grant_type: 'authorization_code', code, redirect_uri: config.redirectUri }),
    refresh: async (refreshToken: string) => (await token({ grant_type: 'refresh_token', refresh_token: refreshToken })).access_token,
    /** For a device that keeps its own refresh token: a key that opens Gmail for about an hour. */
    async pass(refreshToken: string) {
      const { access_token, expires_in } = await token({ grant_type: 'refresh_token', refresh_token: refreshToken });
      return { access: access_token, expiresAt: new Date(Date.now() + (expires_in ?? 3600) * 1000).toISOString() };
    },
    async revoke(refreshToken: string) {
      const res = await call('https://oauth2.googleapis.com/revoke', { method: 'POST', body: new URLSearchParams({ token: refreshToken }) });
      await res.body?.cancel();
    },
    async email(accessToken: string) {
      const profile = await get<{ emailAddress: string }>(accessToken, 'profile');
      if (!profile) throw new GoogleProblem('Gmail returned no profile.');
      return profile.emailAddress;
    },
    /** Newest first, as Gmail returns them. Gmail counts whole seconds, so [before] itself is included. */
    async list(accessToken: string, after: Date, before?: Date): Promise<string[]> {
      const seconds = (at: Date) => Math.floor(at.getTime() / 1000);
      const when = `after:${seconds(after)}${before ? ` before:${seconds(before) + 1}` : ''}`;
      const ids: string[] = [];
      let page: string | undefined;
      do {
        const q = new URLSearchParams({ q: `${MONEY_MAIL} ${when}`, maxResults: '500', ...(page && { pageToken: page }) });
        const res = await get<{ messages?: { id: string }[]; nextPageToken?: string }>(accessToken, `messages?${q}`);
        ids.push(...(res?.messages ?? []).map((m) => m.id));
        page = res?.nextPageToken;
      } while (page);
      return ids;
    },
    message: (accessToken: string, id: string) => get<GmailMessage>(accessToken, `messages/${encodeURIComponent(id)}?format=full`),
    /** Only the email's Message-ID header, which Gmail's search can find. Undefined when the email is gone. */
    async messageId(accessToken: string, id: string): Promise<string | undefined> {
      const m = await get<{ payload?: { headers?: { name: string; value: string }[] } }>(accessToken, `messages/${encodeURIComponent(id)}?format=metadata&metadataHeaders=Message-ID`);
      return m?.payload?.headers?.find((h) => h.name.toLowerCase() === 'message-id')?.value;
    },
  };
}

/** Google's own short word for what went wrong, such as "rateLimitExceeded". Nothing else of its answer is kept. */
async function reasonOf(res: Response): Promise<string> {
  const body = await res.json().catch(() => undefined) as { error?: { errors?: { reason?: unknown }[] } } | undefined;
  const reason = body?.error?.errors?.[0]?.reason;
  return typeof reason === 'string' && /^\w{1,60}$/.test(reason) ? reason : 'without a reason';
}

export type Google = ReturnType<typeof google>;

/**
 * Opens one email in Gmail, in the account it came to. Gmail's own address for an email can't be made from the API's
 * id, and `#all/<id>` works only in a Gmail tab that is open already, so this searches for its Message-ID.
 */
export function gmailLink(account: string, messageId: string): string {
  const id = messageId.replace(/^<|>$/g, '');
  return `https://mail.google.com/mail/?authuser=${encodeURIComponent(account)}#search/rfc822msgid:${encodeURIComponent(id)}`;
}
