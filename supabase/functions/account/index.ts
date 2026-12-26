import { handleAccount } from '../../../server/account.ts';
import { google } from '../../../server/google.ts';
import { fromOurApp } from '../../../server/web.ts';
import { base, db, need, origins, user } from '../_shared/start.ts';

const env = {
  db,
  google: google({ clientId: need('GOOGLE_CLIENT_ID'), clientSecret: need('GOOGLE_CLIENT_SECRET'), redirectUri: `${base}/functions/v1/gmail/callback` }),
  user,
};

Deno.serve((req) => fromOurApp(req, origins, () => handleAccount(req, env)));
