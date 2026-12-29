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

The main README lists the [secrets](../README.md#putting-it-online) and settings. Only Mahin has the accounts behind them.

## Putting a change online

The order matters, because the server and the app expect the database to be ready:

1. **Database first.** Mahin approves the migration, and it is run on the live project.
2. **Server second.** In GitHub Actions, run "Put online" and pick the server.
3. **Web app last.** Run it again and pick the web app.

Don't merge code into `main` that needs a migration before that migration is live, because the next person to put `main` online would break it. If it has to be merged first, say so clearly in the pull request.

## Traps we have met

- **Never run `supabase db push` on the live project.** Its list of migrations has other numbers and names than the files here, and some files were run together as one. The command would try to run them again. Compare what is in the database, not the list.
- **To run one migration on the live project,** first check with `supabase db query --remote=<ref> --read-only "…"` that its change isn't there yet. Then run only that file: `supabase db query --remote=<ref> --yes --file supabase/migrations/<file>.sql`. `20261228130000_not_trips.sql` ran this way on 28 December. `20261229140000_not_quiet.sql` ran this way on 29 December, with Mahin's yes.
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

Step 3 needs one migration, `20261228120000_sync_across_devices.sql`. It adds three tables that hold only locked boxes: `locked_changes` (one row per change), `locked_keys` (the data key, locked with the way back in) and `device_handoffs` (the data key on its way to a new device). Mahin approved it on 28 December. It ran on the live project on 29 December (not on 28 December, as this page said before), and right after it `20261229130000_locked_key_check.sql`, which adds `key_check` to `locked_keys` and `locked_changes`, the `keep_data_key` trigger, and takes away a device's right to delete those rows. Both were checked on the live project afterwards. Step 2 needs `20261229120000_device_gmail_keys.sql` (one server-only table with a hash of each device's Gmail key, so `/gmail/pass` swaps a key only for its own person). It waits for Mahin's yes.

Step 3 is built (`app/lib/sync/`): the tables, sending the locked data key, each device merging the others' changes, and adding a device with the QR code or the way back in.

### Step 4: the plan for the move

Nothing in this plan has run yet. **Mahin's yes** marks each step that needs Mahin's yes for that step. Do the steps in order, and stop at the first one that fails.

What is still missing before the move can start:

- **The download** is built, but not tried on the live project. `GET /functions/v1/gmail/download` (`server/download.ts`) sends the person's own rows of every table the device keeps, read in one transaction, with the message text and kept pieces opened with `MESSAGE_KEY`. `DeviceCalls.moveHere` (`app/lib/local/from_server.dart`) takes them only on a device that keeps none of them yet. It gives entries made from messages, and questions, the ids every device makes from their keys, so a correction made on one device finds its entry on the others, and rebuilds. It keeps nothing when a text couldn't be opened, when a row belongs to someone else, or when the rebuild would lose a row the person made or changed. "Move your money here" in Privacy and security (`app/lib/kept/move_here.dart`, P26) starts it, only in an `ON_DEVICE` build on a device with none of the data yet. The SMS from the Shortcut are only on the server, so they can't be read again from Gmail; the download brings them.
- **Live tries.** A build with `ON_DEVICE` no longer sends "SMS key" or "Stop" (`/functions/v1/sms/key`, `/sms/stop`) to the live server, so it can't replace or end the key Mahin's Shortcut uses now (`app/lib/local/device_calls.dart`). "Disconnect Gmail" on the device asks Google to end the device's key, and keeps it as "to revoke" until Google says it is ended, also over a restart without internet (`app/lib/local/device_gmail.dart`). Google may then end the server's Gmail access too, so nobody presses it on a device before step 5 of the table above. It still sends sign-in, sign-out of other phones, deleting the account, and sync's locked rows.
- **The iPhone build with `ON_DEVICE` and the real server** hasn't been tried on the iPhone yet. The same build against a local Supabase with invented data passed on 29 December 2026 ([status.md](status.md)). It waits for Mahin's yes, because the install replaces his app. The safe try now is that build against a local Supabase on the Mac (`supabase start`), with invented data.

Before the move:

1. **Mahin's yes.** Two-step sign-in is on for Mahin's Google, email and Supabase accounts (G7).
2. **Mahin's yes.** A full backup of the live database. The free plan keeps none. Mahin runs `pg_dump --format=custom` with the database's connection string (Supabase, Project settings, Database) on his Mac, into an encrypted disk image, never into this repository. `MESSAGE_KEY` is saved in his password manager next to it, because the message text in the backup can't be read without it.
3. The backup is tested: it is restored into a local Supabase (`supabase start`, then `pg_restore`), and its row count for each table equals the live one from step 4.
4. **Mahin's yes.** The row count of each table on the live project, with `supabase db query --remote=<ref> --read-only "select count(*) from …"`. Only counts, never rows. The counts are kept beside the backup, not here.

The move:

5. **Mahin's yes.** Mahin stops making changes in the web app until step 9, so nothing is made in two places at once.
6. **Mahin's yes.** The iPhone build with `ON_DEVICE` is installed on Mahin's iPhone. It downloads his data, locks it in the phone's SQLCipher file and rebuilds the entries.
7. **Mahin's yes.** On the iPhone, Mahin turns on sync and picks the recovery key as the way back in, and writes it down. The locked key goes to `locked_keys`, and each change to `locked_changes`.
8. **Mahin's yes.** The web app with `ON_DEVICE` opens with "No other device? Use your recovery key", which also proves the recovery key works. It gets the data through sync.

Checking that nothing was lost:

9. On the iPhone and on the web, the number of rows in each table equals the server's count from step 4 (for entries, the count after the rebuild). Each account's amount and each month's spending and income are the same as in the web app with server reading, side by side. Every open Inbox question is there.
10. The iPhone is restarted, and Sumbeam is opened before and after the first unlock. The data is still there, and no new data key was made.

Going back, if a step fails:

- Until step 5 of the table above, the server still has everything and still reads Gmail. Going back means using the web app and the iPhone build without `ON_DEVICE`, as before. Changes made on a device after step 6 don't reach the server, so they are made again by hand. Signing out removes a device's copy.
- The rows that sync added to `locked_changes` and `locked_keys` hold only locked boxes. **Mahin's yes** to delete them, only if the move starts again from the beginning.
- Step 5 of the table above (deleting the readable data) waits until steps 9 and 10 pass on two devices, and for **Mahin's yes**. After it, the only way back is the backup from step 2, restored into a new Supabase project. So the backup and `MESSAGE_KEY` are kept until Mahin decides they can go.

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
