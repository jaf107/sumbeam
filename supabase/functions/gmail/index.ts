import { google } from '../../../server/google.ts';
import { handle } from '../../../server/routes.ts';
import { seal } from '../../../server/seal.ts';
import { fromOurApp } from '../../../server/web.ts';
import { base, db, guest, need, origins, user } from '../_shared/start.ts';

const env = {
  db,
  google: google({ clientId: need('GOOGLE_CLIENT_ID'), clientSecret: need('GOOGLE_CLIENT_SECRET'), redirectUri: `${base}/functions/v1/gmail/callback` }),
  seal: await seal(need('MESSAGE_KEY')),
  user,
  guest,
  appUrl: Deno.env.get('APP_GMAIL_URL') ?? 'https://sumbeam.app/',
};

Deno.serve((req) => fromOurApp(req, origins, () => handle(req, env)));
