import { seal } from '../../../server/seal.ts';
import { handleSms } from '../../../server/sms.ts';
import { fromOurApp } from '../../../server/web.ts';
import { db, need, origins, user } from '../_shared/start.ts';

const env = { db, seal: await seal(need('MESSAGE_KEY')), user };

Deno.serve((req) => fromOurApp(req, origins, () => handleSms(req, env)));
