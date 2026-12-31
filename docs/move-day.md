# Move day

The day Mahin's data moves from our server to his devices, and our server stops reading his messages (P1 to P19, S21). This page is the order and the owner of each step. The long commands are in [live-system.md, step 4](live-system.md#step-4-the-runbook-for-the-move).

Do the steps in order, and stop at the first check that fails. Every step that changes or reads the live project needs Mahin's yes, which the moderator collects for the whole list first. Values in angle brackets come from Mahin's accounts and stay out of this repository. `<id>` is Mahin's user id in Supabase, Authentication, Users.

Rehearsed on 1 January 2027 on a local Supabase with invented data, server stop included ([status.md](status.md)).

## Before the day

| # | Step | Who | Check |
| --- | --- | --- | --- |
| B1 | The reader fixes, the Android work and the apps' own Gmail keys (PKCE, branch `claude/phone-gmail-keys-2be5e9`) are merged and online. | Moderator | `main` has them; "Put online" ran for the server. |
| B2 | Run `supabase/migrations/20270101120000_moved_off_server.sql` on the live project. Then put the server online (`gmail` and `sms`). Safe before the move: nobody is in `moved_off_server`. | Moderator | `select count(*) from public.moved_off_server` gives 0. sumbeam.app still syncs Gmail. |
| B3 | Two-step sign-in on for Google, email, Supabase and GitHub (G7). | Mahin | Each account's security page. |
| B4 | The email Shortcut sends bank SMS to Gmail (P22), and the old Shortcut automation that sends to `/sms/add` is deleted on the iPhone. | Mahin | A new bKash SMS shows in Gmail with "TrxID". |
| B5 | Make Google's iOS client for the apps and send its id to the moderator ([live-system](live-system.md#gmail-in-the-iphone-and-mac-apps)). | Mahin | The moderator has `<id>.apps.googleusercontent.com`. |
| B6 | On the iPhone, Settings, Display, Auto-Lock is "Never" for the day. The move page doesn't keep the screen on by itself. | Mahin | — |

## The move

| # | Step | Who | Check | Going back |
| --- | --- | --- | --- | --- |
| 1 | The backup: encrypted image, `pg_dump`, row counts, restore check ([live-system part 1](live-system.md#1-the-backup)). | Moderator, Mahin types the database password | "Every table has the same count". The image's password and `MESSAGE_KEY` are in Mahin's password manager. | Nothing changed yet. |
| 2 | Build the iPhone and Mac apps with `ON_DEVICE=true`, the live address and `--dart-define=GOOGLE_CLIENT=<id>.apps.googleusercontent.com` from B5 ([part 2](live-system.md#2-the-builds)). | Moderator, on Mahin's Mac | Both builds finish. Without `GOOGLE_CLIENT`, Settings says "Gmail isn’t set up in this build." | — |
| 3 | Mahin stops changing things in the web app until step 8. | Mahin | — | — |
| 4 | Install the iPhone build, sign in, Privacy and security, **Move your money here** ([part 3](live-system.md#3-the-move)). | Mahin | "Your money is on this phone now", and its counts equal `accounts` and `entries` in `live-counts.json`. | Sign out on the iPhone and install the normal build. The server still has everything. |
| 5 | On the iPhone: connect Gmail (the app gets its key straight from Google), turn on **Sync across devices**, pick the recovery key and write it on paper. Never press "Disconnect Gmail" in the web app: it shares the server's Google client. | Mahin | Settings shows Gmail connected and "This device syncs". | As step 4. |
| 6 | Open the Mac build and use **No other device? Use your recovery key**. | Mahin | The Mac shows the same accounts. | Sign out on the Mac. |
| 7 | The checks of [part 4](live-system.md#4-the-checks): amounts, this and last month, Inbox count, three remembered payments, a note syncs, a restart, a new SMS and email arrive on the iPhone by themselves. | Mahin, the moderator reads the counts | Every box ticked. | As step 4. Changes made on a device since then are typed again in the web app. |
| 8 | "Put online", `web app, on device`. Reload sumbeam.app in Mahin's browser and join with the recovery key ([part 5](live-system.md#5-the-web-app-joins)). | Moderator runs it, Mahin joins | Same accounts and Inbox count as the iPhone; a change syncs both ways. | "Put online", `web app`. The server's build opens, still signed in. |

## The server stops reading (step 5 of moving off server reading)

Only after every check above passed, on a later day if Mahin wants a few days of the devices first. Until S1 the server goes on reading Gmail, and that is the way back.

| # | Step | Who | Check | Going back |
| --- | --- | --- | --- | --- |
| S1 | `supabase db query --remote=<ref> "select private.stop_server_reading('<id>')"`. It marks Mahin in `moved_off_server`, deletes the server's Gmail connection and its key in the vault without asking Google to end it (the web app shares that Google client), and deletes the Shortcut's SMS key. From now on the server refuses to read or rebuild for him (`410 moved`). It still swaps the web app's Google key (`/gmail/pass`); the iPhone and Mac apps renew theirs with Google directly. | Moderator | `select (select count(*) from public.gmail_connections where user_id = '<id>') as gmail, (select count(*) from public.sms_keys where user_id = '<id>') as sms, (select count(*) from public.moved_off_server where user_id = '<id>') as moved` gives 0, 0, 1. A new bank email still reaches the iPhone and the web app, which proves the devices' Gmail keys still work. | `delete from public.moved_off_server where user_id = '<id>'`, then Mahin connects Gmail in a normal build again. The server reads Gmail again from the start Mahin picks, and skips the emails it has. |
| S2 | A week later, if nothing went wrong: `supabase db query --remote=<ref> "select private.delete_server_copy('<id>')"`. It deletes every readable row of his: messages, readings, entries, accounts and the rest. It keeps sign-ins, `devices`, sync's locked tables and the hashes of the devices' Gmail keys. | Moderator | The read-only counts of `node dev/count_rows.ts sql` on live give 0 for every table but those. The iPhone, Mac and web still open with everything. | Only the backup: `pg_restore` of `live.dump` into a new project, with the same `MESSAGE_KEY`. |

What stays after S2, on purpose:

- `MESSAGE_KEY` stays in the function secrets. The `gmail` function needs it to start, also for the web app's `/gmail/pass`, and the backup can't be read without it. Removing it needs a server change first.
- The `gmail-sync` schedule stays. It calls the server only while someone has a Gmail connection, so it does nothing.
- The `sms` function stays. It refuses a moved person. It goes when nobody uses the server's SMS path.
- The rates schedule, function and table stay. They hold nothing about any person.
