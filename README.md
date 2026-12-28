# Sumbeam

Reads bank, card and wallet messages and turns them into one entry per real event. No bank-specific templates.

**New here, or on a new computer?** Start with [CONTRIBUTING.md](CONTRIBUTING.md). Everything else about the project, from the requirements to what was decided and why, is in [docs/](docs/README.md).

- `app/`: the phone app, in Flutter. Start with [its own README](app/README.md).
- `reader/`: the message reader, in Dart. The phone and the server both use it, so they always agree.
  - `lib/src/read.dart`: one message in, one reading out. Anything uncertain is listed in `doubts`.
  - `lib/src/match.dart`: merges duplicate messages, pairs your own transfers, checks balances and raises inbox questions.
  - `lib/src/totals.dart`: what each purchase really cost after charges given back and money friends returned.
  - `lib/src/email.dart`: turns an email into plain text and hides long numbers before anything is saved.
  - `web/server.dart`: the door the server uses. `npm run build` compiles it to `server/compiled/reader.js`, which is not committed.
- `server/`: connects Gmail, takes in SMS and rebuilds the entries. On Supabase it runs as three functions: `gmail`, `sms` and `account`.
- `supabase/`: the database tables, locked to each person, the three functions and the schedule that checks mail every three hours, and every minute while mail is still waiting to be read.
- `online/`: the two programs that put Sumbeam online, and how Cloudflare serves the web app.
- `docs/`: what Sumbeam must do, how it works and why.
- `test/` and `reader/test/`: every name, number and amount is invented. Never add real messages.

You need Node 22.18 or later and Flutter 3.50, which brings Dart.

| To do this | Run |
| --- | --- |
| Set up | `npm install`, then `npm run build` |
| Test the reader | `cd reader`, then `dart test` |
| Run the app | `cd app`, then `flutter run` |
| Test the app | `cd app`, then `flutter test` |
| Test the server | `npm test` and `npm run typecheck` |

Run `npm run build` again after changing anything in `reader/`, and before putting the function on Supabase.

## How entries are kept

| Table | Holds |
| --- | --- |
| `messages` | The encrypted text, emptied after 90 days |
| `readings` | What the reader found in each message, and the words it used (encrypted), kept for good |
| `entries` | One row per real payment, rebuilt from the readings |
| `corrections` | What the person changed or deleted, never touched by a rebuild |
| `shown_entries` | The two above together. The app shows this one |

A deleted entry can come back for 30 days. Then it is erased, and its message stays only as an empty mark.

`test/privacy.test.ts` checks that one person can't reach another's rows. A new table fails it until you add a sample row there.

`dev/small_supabase.ts` runs the real tables on your own machine, with nothing online. `app/test/whole_trip_test.dart` uses it to save every kind of change, load it again and check that the person sees the same thing. Run `npm ci` and `npm run build` once before the app's tests.

## Gmail

1. The app calls `POST /start` and opens the Google page it gets back.
2. Google returns to `/callback`, which passes the code to the app at `sumbeam://gmail`.
3. The app, still signed in, sends the code to `POST /finish`. This stops anyone from attaching your Gmail to their account.
4. `POST /sync` fetches mail, 100 messages a run, from the last 90 days at first. Call it until `more` is false. Google allows about 100 full emails a minute for each person; when that is used up, the run keeps what it read and answers `limited`, and the caller waits a little before the next one.

`GET /status`, `GET /message?id=` (the text behind an entry), `POST /rebuild` (after accounts change) and `POST /disconnect` do the rest. Access is read-only. Codes, bills, offers and receipts that show no account number are read in memory and not saved. A receipt that says it was paid in cash is the exception: only its total, its cash line and its date are saved.

The functions need `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` and `MESSAGE_KEY` in Supabase's function secrets. Make the last one with `openssl rand -base64 32`. Losing it makes saved message text unreadable, but the entries stay. `APP_GMAIL_URL` changes the return address while testing. The check for new mail starts once the project's address is saved in the vault; see `supabase/migrations/20261225110100_gmail_schedule.sql`.

Not handled yet: the AI fallback for messages the rules can't read.

## SMS

1. The signed-in app asks `POST /sms/key` for a key. It is shown once, and only its fingerprint is saved. Asking again ends the old key, and `POST /sms/stop` ends it for good.
2. The person puts the key in an iPhone Shortcut, which sends each SMS to `POST /sms/add` with the header `Authorization: Bearer <key>` and the body `{"text": "…", "sender": "…"}`. The key can only add messages, up to 300 a day, and always hears the same answer.
3. The app sends an SMS the person pasted to `POST /sms/paste`.

Login codes, offers and private messages are forgotten straight away: they are never saved or logged. Long numbers are hidden, and the rest is encrypted before it is saved.

`GET /account/phones` lists where the person is signed in, and `POST /account/sign-out` ends one of those. `POST /account/delete` ends Gmail's access and removes the person and everything of theirs. There is no way back.

Browsers may only ask from `https://sumbeam.app`. While testing, `APP_ORIGINS` allows other addresses, with a comma between them.

## Putting it online

Nothing goes online by itself. On GitHub, open Actions, choose "Put online", press "Run workflow" and pick the web app or the server. It always uses `main`. A change to the database is not part of this; it is looked at and run by a person first.

Cloudflare serves the web app at `https://sumbeam.app` and holds only its files. Supabase holds the data and runs the functions.

Set these secrets once on GitHub, under Settings, "Secrets and variables", Actions. Never put one in a file or a chat. The project's address and its publishable key are no secrets, so they are in `.github/workflows/put-online.yml`.

| Name | What it is |
| --- | --- |
| `CLOUDFLARE_ACCOUNT_ID` | The Cloudflare account |
| `CLOUDFLARE_API_TOKEN` | Made from Cloudflare's "Edit Cloudflare Workers" choice, for this account and `sumbeam.app` only |
| `SUPABASE_ACCESS_TOKEN` | An access token from Supabase |

The jobs that build and test never see a secret. The ones that do only send finished files, with programs locked to exact versions in `online/package-lock.json`.

### The email with the sign-in code

Resend sends it from `sumbeam.app`, because the sender built into Supabase is only for trying things out. In Supabase, under Authentication:

- Emails: `supabase/emails/code.html` is the text for "Confirm sign up", "Magic link or OTP" and "Change email address". It holds a code and no link, since a link in an email is easy to fake.
- Sign In / Providers, Email: codes have 6 digits and end after 600 seconds, and an email address has to be confirmed.
- URL Configuration: the Site URL is `https://sumbeam.app`. Google's page sends the person back there.

### Signing in with Google

The app asks Supabase which ways to sign in are switched on and shows only those, so nothing has to be put online again.

1. In Google Cloud, use a project of its own, not the one for Gmail. That one is in Personal mode and lets in one person only. Set the audience to External and publish it. Signing in asks only for the name and email address, which Google allows without a review.
2. Make a client for a web application. Its redirect address is `https://<project>.supabase.co/auth/v1/callback`.
3. In Supabase, under Authentication, Sign In / Providers: enter the client's ID and secret under Google and switch it on. Also switch on "Allow manual linking", so that people can connect Google to the account they have.

Someone who signs in with Google and has an account with the same confirmed email gets that account. This is why emails have to be confirmed. Apple works the same way once it is switched on. It needs Apple's paid membership.
