# Sumbeam

Reads bank, card and wallet messages and turns them into one entry per real event. No bank-specific templates.

- `src/read.ts`: one message in, one reading out. Anything uncertain is listed in `doubts`.
- `src/match.ts`: merges duplicate messages, pairs your own transfers, checks balances and raises inbox questions.
- `src/totals.ts`: what each purchase really cost after charges given back and money friends returned.
- `src/email.ts`: turns an email into plain text and hides long numbers before anything is saved.
- `server/`: connects Gmail, fetches new mail and rebuilds the entries. It runs as the `gmail` function on Supabase.
- `supabase/`: the database tables, locked to each person, the `gmail` function and its five-minute schedule.
- `test/`: every name, number and amount is invented. Never add real messages here.

Run `npm install`, then `npm test` and `npm run typecheck` (Node 22.18 or later).

## Gmail

1. The app calls `POST /start` and opens the Google page it gets back.
2. Google returns to `/callback`, which passes the code to the app at `sumbeam://gmail`.
3. The app, still signed in, sends the code to `POST /finish`. This stops anyone from attaching your Gmail to their account.
4. `POST /sync` fetches mail, 100 messages a run, from the last 90 days at first. Call it until `more` is false.

`GET /status`, `POST /rebuild` (after accounts change) and `POST /disconnect` do the rest. Access is read-only. Codes, bills, offers and receipts that show no account number are read in memory and not saved.

The function needs `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` in Supabase's function secrets. `APP_GMAIL_URL` changes the return address while testing.

Not handled yet: linking refunds to purchases, and the AI fallback for messages the rules can't read.
