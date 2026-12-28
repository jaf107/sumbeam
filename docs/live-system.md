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
- **To run one migration on the live project,** first check with `supabase db query --remote=<ref> --read-only "…"` that its change isn't there yet. Then run only that file: `supabase db query --remote=<ref> --yes --file supabase/migrations/<file>.sql`. `20261228130000_not_trips.sql` ran this way on 28 December.
- **Gmail has a limit.** It allows about 100 full emails a minute for each person. The server then answers `limited`, and the app waits.
- **Supabase's email templates** can take about ten minutes to change.
- **Some keys end.** The Supabase token in GitHub ends about 26 March 2027. The Cloudflare token may end around the same time.
- **The free Supabase plan** makes no backups and pauses after a week without use.
- **Losing `MESSAGE_KEY`** makes the saved message text unreadable for good.

## Moving off server reading

Decided on 28 December: our server must stop reading anyone's money (requirements P1 to P19). Until step 5, it still reads Gmail for Mahin. Each step is its own pull request, and each change to the live system needs Mahin's yes.

| Step | What happens | Server still reads? |
| --- | --- | --- |
| 1 | The matching (`server/ledger.ts`) and the corrections on top (the `shown_entries` and `account_amounts` views) move into Dart beside the reader, so a device can run them. | Yes |
| 2 | The web app reads Gmail itself, matches, and keeps everything in its locked copy (`app/lib/kept/`), behind a switch only Mahin turns on. Our server only swaps the Google key for a one-hour pass (P20). | Yes |
| 3 | "Sync across devices": locked changes, the QR code to add a device, the passkey and the recovery key. | Yes |

Step 3 needs one migration, `20261228120000_sync_across_devices.sql`. It adds three tables that hold only locked boxes: `locked_changes` (one row per change), `locked_keys` (the data key, locked with the way back in) and `device_handoffs` (the data key on its way to a new device). Mahin approved it, and it ran on the live project on 28 December.

Step 3 is built (`app/lib/sync/`): the tables, sending the locked data key, each device merging the others' changes, and adding a device with the QR code or the way back in.
| 4 | Mahin's data moves: a device downloads it, locks it and syncs it. Sync is a version 2 feature for everyone else, but it stays in use for this move (Mahin, 28 December). | Yes |
| 5 | Turn off server reading. Delete the readable data, the message key and the Gmail key from the server. The Shortcut's SMS are locked on arrival from now on. | No |
| 6 | Later: the Android app, which reads SMS itself, and the iPhone app. | No |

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
