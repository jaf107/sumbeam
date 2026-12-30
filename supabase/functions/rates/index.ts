import { handleRates } from '../../../server/rates.ts';
import { db } from '../_shared/start.ts';

// Only the database's daily schedule calls this, with its own secret. No browser and no person ever does.
Deno.serve((req) => handleRates(req, db));
