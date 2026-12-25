# Sumbeam core

Reads bank, card and wallet messages and turns them into one entry per real event. No bank-specific templates, no dependencies.

- `src/read.ts`: one message in, one reading out. Anything uncertain is listed in `doubts`.
- `src/match.ts`: merges duplicate messages, pairs your own transfers, checks balances and raises inbox questions.
- `src/totals.ts`: what each purchase really cost after charges given back and money friends returned.
- `supabase/`: the database tables, locked to each person.
- `test/`: every name, number and amount is invented. Never add real messages here.

Run the tests with `npm test` (Node 22.18 or later).

Not handled yet: linking refunds to purchases, and the AI fallback for messages the rules can't read.
