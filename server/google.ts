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

/**
 * Any message that mentions an amount of money and a transaction word. No bank is named, so a new bank works
 * without a change. Everything this finds is read in memory, and only real transactions are saved.
 */
export const MONEY_MAIL =
  '{BDT Tk Taka USD ৳} {transaction debited credited payment transferred withdrawn} -in:sent -in:drafts -in:chats -category:promotions';

export function google(config: GoogleConfig) {
  const call = config.fetch ?? fetch;

  async function token(params: Record<string, string>) {
    const res = await call('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ client_id: config.clientId, client_secret: config.clientSecret, ...params }),
    });
    const body = await res.json() as { access_token?: string; refresh_token?: string; scope?: string; error?: string };
    if (body.error === 'invalid_grant') throw new ReconnectNeeded('Google access has ended.');
    if (!res.ok || !body.access_token) throw new GoogleProblem(`Google sign-in failed (${res.status} ${body.error ?? ''}).`);
    return body as { access_token: string; refresh_token?: string; scope?: string };
  }

  async function get<T>(accessToken: string, path: string): Promise<T | undefined> {
    for (let attempt = 0; ; attempt++) {
      const res = await call(`https://gmail.googleapis.com/gmail/v1/users/me/${path}`, { headers: { authorization: `Bearer ${accessToken}` } });
      if (res.ok) return await res.json() as T;
      await res.body?.cancel();
      if (res.status === 404) return undefined; // deleted since it was listed
      if (res.status === 401) throw new ReconnectNeeded('Google refused the access token.');
      if ((res.status !== 429 && res.status < 500) || attempt === 3) throw new GoogleProblem(`Gmail answered ${res.status}.`);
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
    async revoke(refreshToken: string) {
      const res = await call('https://oauth2.googleapis.com/revoke', { method: 'POST', body: new URLSearchParams({ token: refreshToken }) });
      await res.body?.cancel();
    },
    async email(accessToken: string) {
      const profile = await get<{ emailAddress: string }>(accessToken, 'profile');
      if (!profile) throw new GoogleProblem('Gmail returned no profile.');
      return profile.emailAddress;
    },
    /** Newest first, as Gmail returns them. */
    async list(accessToken: string, afterSeconds: number): Promise<string[]> {
      const ids: string[] = [];
      let page: string | undefined;
      do {
        const q = new URLSearchParams({ q: `${MONEY_MAIL} after:${afterSeconds}`, maxResults: '500', ...(page && { pageToken: page }) });
        const res = await get<{ messages?: { id: string }[]; nextPageToken?: string }>(accessToken, `messages?${q}`);
        ids.push(...(res?.messages ?? []).map((m) => m.id));
        page = res?.nextPageToken;
      } while (page);
      return ids;
    },
    message: (accessToken: string, id: string) => get<GmailMessage>(accessToken, `messages/${encodeURIComponent(id)}?format=full`),
  };
}

export type Google = ReturnType<typeof google>;
