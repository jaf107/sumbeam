# The live system

> [!WARNING]
> The live database holds Mahin's real money data. Nobody opens entries or messages there, tests there or changes it without Mahin's yes. Everything can be built and tested on your own machine.

| Part | Where | Holds |
| --- | --- | --- |
| Web app | Cloudflare, `sumbeam.app` | Only the app's files |
| Data, sign-in and functions | Supabase, Mumbai, project `finance-app` | Everything of the person |
| Sign-in emails | Resend, from `sumbeam.app` | Nothing we need |
| Reading Gmail | A Google Cloud project in "Personal" mode | Lets in only the account that made it |
| Domain | Cloudflare | Paid until 26 December 2027 |
| The day's exchange rates (C34) | fawazahmed0's currency-api on jsDelivr and its Cloudflare mirror, and [ExchangeRate-API](https://www.exchangerate-api.com)'s open access | Nothing. Our server only reads their public rates, with no key and nothing about any person |

The main README lists the [secrets](../README.md#putting-it-online) and settings. Only Mahin has the accounts behind them.

## Putting a change online

The order matters, because the server and the app expect the database to be ready:

1. **Database first.** Mahin approves the migration, and it is run on the live project.
2. **Server second.** In GitHub Actions, run "Put online" and pick the server.
3. **Web app last.** Run it again and pick the web app.

The choice `web app, on device` builds the web app that keeps everything in the browser. It replaces the web app at sumbeam.app, so it runs only on the move day ([step 4](#step-4-the-runbook-for-the-move)).

Don't merge code into `main` that needs a migration before that migration is live, because the next person to put `main` online would break it. If it has to be merged first, say so clearly in the pull request.

## Traps we have met

- **Never run `supabase db push` on the live project.** Its list of migrations has other numbers and names than the files here, and some files were run together as one. The command would try to run them again. Compare what is in the database, not the list.
- **To run one migration on the live project,** first check with `supabase db query --remote=<ref> --read-only "…"` that its change isn't there yet. Then run only that file: `supabase db query --remote=<ref> --yes --file supabase/migrations/<file>.sql`. `20261228130000_not_trips.sql` ran this way on 28 December. `20261229140000_not_quiet.sql` ran this way on 29 December, with Mahin's yes. `20261229160000_provident_fund.sql` and `20261229170000_no_needless_deletes.sql` ran on 29 December, with Mahin's yes, and a read-only query checked both afterwards. `20261230120000_card_limit_and_picture.sql` ran on 30 December, with Mahin's yes; a read-only query found none of its five columns before and all five after. `20261230150000_card_statements.sql` ran on 30 December, with Mahin's yes; a read-only query found no `card_statements` table before, and after it found the table with row level security on and 1 policy. `20261230180000_move_inside_card.sql` (CC20) ran on 30 December, with Mahin's yes; a read-only query found `entries_check` without `kind = 'transfer'` before and with it after. `20261230200000_card_left.sql` (CC19, CC21) ran on 30 December, with Mahin's yes; a read-only query found `shown_entries` with the same 24 columns in the same order and no `card_left` before, and after it found `card_left` on `entries` and on the view, and every Gmail connection marked stale. `20270101160000_delete_locked_copy.sql` (P11) ran on 2 January 2027, with Mahin's yes; a query of the table's structure alone found no `delete_check` on `locked_keys` before, and the column and the new guard after.
- **Waiting to run:** `20261230150000_card_statements.sql` (CC18) adds `card_statements`, which only the phone fills; on the server it stays empty, and a person may only read their own rows. The app loads this table, so it must run on the live project before the pull request that adds it is merged.
- **The day's rates (C34):** `20261231120000_day_rates.sql` adds `rates`: the day's rates, with nothing about any person. Every signed-in person may read it, and only the server's own key writes it. `20261231120100_day_rates_schedule.sql` adds the vault secret `rates_cron` and the `day-rates` schedule, which calls `/functions/v1/rates` every day at 00:30 UTC. Both ran on the live project on 31 December, with Mahin's yes. A read-only query found no `rates` table, no `rates_cron` secret and no `day-rates` job before, and after it found the table with row level security on and 1 policy, the secret and the job. The job ran once by hand the same day: it answered 200 and saved 28 rows for 30 December from currency-api. To run it again without waiting for the morning, run the job's own command from `cron.job` by hand; it writes only public rates.
- **The rate job fails quietly.** It saves a currency only when both sources agree, or one source is near the last saved rate. When nothing passes, it writes nothing, yesterday's rows stay, and the function's log says `rates: nothing saved`. A skipped currency shows as `rates: skipped` with its code. The reader then uses the newest day up to 7 days old, then the fixed table.
- **Gmail has a limit.** It allows about 100 full emails a minute for each person. The server then answers `limited`, and the app waits.
- **Supabase's email templates** can take about ten minutes to change.
- **Some keys end.** The Supabase token in GitHub ends about 26 March 2027. The Cloudflare token may end around the same time.
- **Keep "Secure email change" on** in Supabase's sign-in settings (Authentication, then Email). It asks for a code from the old address and the new one. Without it, a stolen sign-in could move the account to its own email, get a fresh code there, and delete the account, which needs a code from the last 5 minutes (`server/account.ts`). Codes should end after 10 minutes, as the app says.
- **Keep sign-in by phone off.** Supabase marks a checked text-message code the same as an email code, so a stolen sign-in that adds its own phone number could pass the check for deleting the account.
- **The free Supabase plan** makes no backups and pauses after a week without use.
- **Losing `MESSAGE_KEY`** makes the saved message text unreadable for good.

## Moving off server reading

Decided on 28 December: our server must stop reading anyone's money (requirements P1 to P19). Until step 5, it still reads Gmail for Mahin. Each step is its own pull request, and each change to the live system needs Mahin's yes.

| Step | What happens | Server still reads? |
| --- | --- | --- |
| 1 | The matching (`server/ledger.ts`) and the corrections on top (the `shown_entries` and `account_amounts` views) move into Dart beside the reader, so a device can run them. | Yes |
| 2 | The web app reads Gmail itself, matches, and keeps everything in its locked copy (`app/lib/kept/`), behind a switch only Mahin turns on. Our server only swaps the Google key for a one-hour pass (P20). | Yes |
| 3 | "Sync across devices": locked changes, the QR code to add a device, the passkey and the recovery key. | Yes |
| 4 | Mahin's data moves: a device downloads it, locks it and syncs it. Sync is a version 2 feature for everyone else, but it stays in use for this move (Mahin, 28 December). | Yes |
| 5 | Turn off server reading. Delete the readable data, the message key and the Gmail key from the server. The Shortcut's SMS are locked on arrival from now on. | No |
| 6 | Later: the Android app, which reads SMS itself, and the iPhone app. | No |

Step 3 needs one migration, `20261228120000_sync_across_devices.sql`. It adds three tables that hold only locked boxes: `locked_changes` (one row per change), `locked_keys` (the data key, locked with the way back in) and `device_handoffs` (the data key on its way to a new device). Mahin approved it on 28 December. It ran on the live project on 29 December (not on 28 December, as this page said before), and right after it `20261229130000_locked_key_check.sql`, which adds `key_check` to `locked_keys` and `locked_changes`, the `keep_data_key` trigger, and takes away a device's right to delete those rows. Both were checked on the live project afterwards. Step 2 needs `20261229120000_device_gmail_keys.sql` (one server-only table with a hash of each device's Gmail key, so `/gmail/pass` swaps a key only for its own person). It ran on the live project on 29 December.

Step 3 is built (`app/lib/sync/`): the tables, sending the locked data key, each device merging the others' changes, and adding a device with the QR code or the way back in.

### Step 4: the runbook for the move

[move-day.md](move-day.md) has the order of the whole day and who does each step. This part has the long commands. Nothing here has run on the live project yet. Mahin does the steps himself, in one session, in this order, and stops at the first one that fails. **Mahin's yes** marks each step that changes or reads the live project. Every value in angle brackets comes from Mahin's own accounts and stays out of this repository: `<ref>` is the project's id in its Supabase address, `<public key>` is the publishable key, `<device id>` comes from `xcrun devicectl list devices`.

#### Before the day

These must be true before the move starts. Each one is its own step, with its own yes.

- [ ] **Mahin's yes.** Two-step sign-in is on for Mahin's Google, email and Supabase accounts (G7).
- [x] The server with `GET /gmail/download` (#109) is online.
- [x] The `ON_DEVICE` iPhone build ran against a local Supabase with invented data: passed 29 Dec, and the whole move with the web joining passed on 31 Dec ([status.md](status.md)).
- [x] The migration `20261229120000_device_gmail_keys.sql` ran on the live project: done 29 Dec, with Mahin's yes. The device needs it to read Gmail, so that new emails after the move reach the device.
- [ ] SMS reach Gmail through the email Shortcut (P22, [technical-plan.md](technical-plan.md#the-iphone-shortcut-for-sms)), and the old Shortcut that sends to `server/sms.ts` is turned off on the iPhone. Otherwise an SMS that comes after the move reaches only the server.
- [x] On the Mac: Xcode, Flutter as in `.github/workflows/checks.yml`, the Supabase CLI, Docker, and `pg_dump` and `pg_restore` of the live database's major version or newer (`brew install postgresql@17`; compare `pg_dump --version` with `select version()` on the live project). Checked 30 Dec: `pg_dump` 17.12, the same as the live database, with Docker, the Supabase CLI and Xcode.

#### 1. The backup

1. **Mahin's yes.** Make an encrypted disk image for the backup, outside this repository, and open it:

   ```bash
   hdiutil create -size 2g -fs APFS -encryption AES-256 -volname SumbeamBackup ~/Documents/Personal/<YYYY-MM-DD>_Sumbeam_Live-Backup.dmg
   ```

   Its password goes into Mahin's password manager, together with `MESSAGE_KEY` from the function secrets. The message text in the backup can't be read without `MESSAGE_KEY`.

2. **Mahin's yes.** Dump the whole live database, schema and data, into the image. The connection string is in Supabase, the project's **Connect** button, **Session pooler**. `read -s` keeps the password out of the shell's history and off the screen:

   ```bash
   read -s DB_URL && export DB_URL
   pg_dump "$DB_URL" --format=custom --no-owner --no-privileges --file /Volumes/SumbeamBackup/live.dump
   ```

   If `pg_dump` says "permission denied" for one of Supabase's own schemas, add `--exclude-schema=<that schema>`. Never exclude `public`, `auth` or `vault`.

3. **Mahin's yes.** Count the rows of every live table. Only counts leave the database:

   ```bash
   supabase db query --remote=<ref> --read-only "$(node dev/count_rows.ts sql)" > /Volumes/SumbeamBackup/live-counts.json
   ```

4. Check that the backup opens. Restore it into a new database on the Mac's own Supabase, count again and compare:

   ```bash
   supabase start
   psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -c 'create database restore_check'
   pg_restore --no-owner --no-privileges --dbname postgresql://postgres:postgres@127.0.0.1:54322/restore_check /Volumes/SumbeamBackup/live.dump
   psql postgresql://postgres:postgres@127.0.0.1:54322/restore_check -At -c "$(node dev/count_rows.ts sql)" > /Volumes/SumbeamBackup/restored-counts.json
   node dev/count_rows.ts compare /Volumes/SumbeamBackup/live-counts.json /Volumes/SumbeamBackup/restored-counts.json
   ```

   `pg_restore` may complain about Supabase's own extensions and roles; that is fine. The compare must say "Every table has the same count". Then drop the copy with `psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -c 'drop database restore_check'`, and close the image.

#### 2. The builds

From `app/`, with the live address and key (the same values as the web app's):

```bash
flutter build ios --release --dart-define=ON_DEVICE=true --dart-define=SERVER=https://<ref>.supabase.co --dart-define=PUBLIC_KEY=<public key> --dart-define=GOOGLE_CLIENT=<apps' Google client id>
flutter build macos --release --dart-define=ON_DEVICE=true --dart-define=SERVER=https://<ref>.supabase.co --dart-define=PUBLIC_KEY=<public key> --dart-define=GOOGLE_CLIENT=<apps' Google client id>
```

The web app's device build is made by GitHub in part 5 below, not on the Mac. Until then sumbeam.app keeps the server's build.

The iPhone build is signed with Mahin's free Apple ID, as in `app/README.md`, so it must be installed again every 7 days. Installing again keeps the app's data; deleting the app deletes the phone's copy.

#### 3. The move

1. **Mahin's yes.** Mahin stops making changes in the web app until the checks below pass, so nothing is made in two places at once. The web app stays open in a browser, for the side-by-side checks.
2. **Mahin's yes.** Install the iPhone build over the current app, and open it:

   ```bash
   xcrun devicectl device install app --device <device id> build/ios/iphoneos/Runner.app
   ```

3. **Mahin's yes.** Sign in; Home opens empty, because the data comes now. Open Settings, Privacy and security, **Move your money here**, and **Start moving**. The page downloads, locks and checks (P25, P26). It must end with "Your money is on this phone now" and its counts of entries and accounts. If it stops, nothing is kept, and the row is still there for another try.
4. On the iPhone, connect Gmail again (the device reads it itself from now on), turn on **Sync across devices**, pick the **recovery key** as the way back in, and write it down on paper.
5. Drag `build/macos/Build/Products/Release/Sumbeam.app` into Applications, open it, and use **No other device? Use your recovery key**. That also proves the recovery key works. The Mac gets the data through sync. The web app joins in step 5, after the checks, because it shows the server's data for them.

#### 4. The checks

Each check compares the iPhone, and then the Mac, with the web app, which still shows the server's data. Stop at the first difference.

- [ ] The accounts count on "Your money is on this phone now" equals `accounts` in `live-counts.json`. The entries count equals `entries` there; it can only differ when the reader changed since the server's last rebuild, and then each difference must be explained before going on.
- [ ] Each account's amount is the same.
- [ ] This month's and last month's spending and income are the same.
- [ ] The Inbox has the same number of open questions.
- [ ] Three payments Mahin remembers, one from an SMS, one from an email and one he typed, are there with the same amount, day, category and note.
- [ ] A change made on the iPhone, such as a note, shows on the Mac after it syncs. Undo it afterwards.
- [ ] The iPhone is restarted. Sumbeam opened before the first unlock shows "Unlock your iPhone once"; after the unlock, the data is still there, and nothing asks for a new key.
- [ ] A new SMS and a new bank email arrive on the iPhone by themselves.

#### 5. The web app joins

The web app keeps the data key only locked, with a key the browser made and can't give out (`app/lib/lock/key_kept_locked.dart`), so it can be a device too. Rehearsed on 30 December with invented data ([status.md](status.md)).

1. **Mahin's yes.** In GitHub Actions, run "Put online" and pick `web app, on device`. It replaces the web app at sumbeam.app.
2. Reload sumbeam.app in the browser Mahin used before. Still signed in, it opens "Add this browser" by itself. Use **No other device? Use your recovery key**. It must end with "This device syncs now", and the same accounts and Inbox count as the iPhone. The old offline copy of the server's build stays in the browser, unused: the device build keeps its own, so it never shows or sends the old one.
- [ ] A change made on the web shows on the iPhone after it syncs, and one made on the iPhone shows on the web. Undo both afterwards.

#### What stays on, and what turns off later

Until step 5 of the table above, the server keeps everything and goes on reading: Gmail every three hours, and the old `/functions/v1/sms` path, which gets nothing once the old Shortcut is off. That is the way back. The device doesn't send its changes there, so the server's copy gets older each day.

Step 5 is its own step, after the checks pass on both devices, and with **Mahin's yes**. [move-day.md](move-day.md#the-server-stops-reading-step-5-of-moving-off-server-reading) has its commands: `private.stop_server_reading` stops the server reading and deletes its Gmail and SMS keys, and a week later `private.delete_server_copy` deletes the readable data. The server then keeps only sign-in, `devices`, the hashes of the web app's Gmail keys and the locked tables of sync (`locked_changes`, `locked_keys`, `device_handoffs`). The rates stay: they hold and read nothing about any person. `MESSAGE_KEY` stays too, because the `gmail` function needs it to start and the backup needs it. One trap: the web app and the server share one Google client, and Google may end every key of that client when one key is ended. So step 5 deletes the server's key without asking Google to end it, and nobody presses "Disconnect Gmail" in the web app before then. The iPhone and Mac apps have their own Google client since 1 January 2027, so their "Disconnect Gmail" can't end the server's key; they never send a key of the server's client to Google.

#### Going back, if a check fails

- Before step 5 of the table above, nothing on the server has changed. Sign out on the iPhone and the Mac, which removes their copies, and install the iPhone build without `ON_DEVICE` again. If the web app had joined, run "Put online" with `web app` again: the server's build opens in the same browser, still signed in, with the server's data (rehearsed on 30 December). Its locked data key and device copy stay in the browser, unused, until Mahin signs out there. Changes made on a device since the move don't reach the server, so they are made again by hand in the web app.
- The rows that sync added to `locked_changes` and `locked_keys` hold only locked boxes. **Mahin's yes** to delete them, only before the move starts again from the beginning.
- After `stop_server_reading` and before `delete_server_copy`, the way back is in [move-day.md](move-day.md#the-server-stops-reading-step-5-of-moving-off-server-reading). After `delete_server_copy`, the only way back is the backup: `pg_restore` of `live.dump` into a new Supabase project, with the same `MESSAGE_KEY`. So the image and `MESSAGE_KEY` are kept until Mahin decides they can go.

## Gmail in the iPhone and Mac apps

The apps get and renew their Gmail key straight from Google (P20, decided 1 January 2027). They need Google's "iOS" client, which serves the Mac too. Both apps have the bundle id `app.sumbeam`, so one client is enough. Mahin makes it once:

1. Open console.cloud.google.com and pick the project that reads Gmail today.
2. Go to **APIs & Services**, then **Credentials**.
3. Press **Create credentials**, then **OAuth client ID**.
4. Set **Application type** to **iOS**, **Name** to `Sumbeam apps` and **Bundle ID** to `app.sumbeam`. Leave the other fields empty.
5. Press **Create** and copy the **Client ID**. There is no secret. Send the id to the moderator.

Nothing else changes: the consent screen and its Gmail permission stay, so the server's reading is not affected. No redirect address or URL scheme is typed; the iOS client allows its own reversed id.

The id is not a secret. The app builds get it beside `SERVER` and `PUBLIC_KEY`: `--dart-define=GOOGLE_CLIENT=<id>.apps.googleusercontent.com`. A build without it says "Gmail isn’t set up in this build." Anonymous sign-ins stay off in live Supabase: nothing needs them.

## Before anyone but Mahin uses the app

- [ ] Split Supabase in two: one project for real data, one for testing (G5, J1).
- [ ] Move to Supabase's paid plan, for daily backups (J2).
- [ ] Register a second Google project for Gmail and pass Google's review. Find out whether the yearly security check still applies when only the device reads Gmail. Personal mode can't be opened to others.
- [ ] Have an outside expert test the security (G10).
- [ ] Get each bank's permission for its logo, or take the logos out (`app/logos/README.md`). Do this only before other people use the app. The letter and the list are in `docs/logo-permission.md`. Mahin sends them himself.
- [ ] Have a Bangladeshi lawyer check the privacy side, and a scholar check Halal.
- [ ] Search the trademark. "Sunbeam" is a known appliance brand.
- [ ] Finish moving off server reading, as above.

## Before anyone else gets into this repository

On a private repository owned by a person, [GitHub gives every collaborator write access](https://docs.github.com/en/enterprise-server@3.19/repositories/managing-your-repositorys-settings-and-features/repository-access-and-collaboration/permission-levels-for-a-personal-account-repository), and [anyone with write access can get at the secrets in Actions](https://docs.github.com/en/actions/reference/security/secure-use). With those, a collaborator could put anything on `sumbeam.app` or replace the functions that read the real data.

- [ ] Split Supabase in two first, as above.
- [ ] Keep the keys out of a collaborator's reach. One way is an [environment that only `main` can use](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments), with `main` protected so that Mahin approves each change. On a private repository this needs GitHub Pro.
- [ ] Turn on two-step sign-in for GitHub, Supabase, Cloudflare, Google and Resend (G7).
