# Working on Sumbeam

You can build and test everything on your own machine with invented data. You need no key, no account and no access to the live system.

## Set up a computer

1. Install [Git](https://git-scm.com), [Node](https://nodejs.org) 24, and [Flutter 3.50.4](https://docs.flutter.dev/install/archive), which brings Dart. These are the versions that GitHub checks with.
2. Get access to this private repository from Mahin, then run:

   ```sh
   git clone https://github.com/jaf107/sumbeam.git
   cd sumbeam
   npm ci
   npm run build
   cd app
   flutter pub get
   flutter run -d chrome
   ```

3. The app opens with an invented person. Type any email address. The code is always 123456.

For the iPhone app you also need a Mac with Xcode, and for Android, Android Studio. The checks run on Linux, so tell us if a step fails on Windows.

On your second computer the steps are the same. **Push before you leave one computer, and pull when you sit down at the other.** Work that isn't pushed exists on one machine only.

## Send in a change

1. Start from the newest `main`: `git switch main`, `git pull`, then `git switch -c fix/short-name`.
2. Change one thing. Add or update its test.
3. Update the words about it in the same change. [docs/README.md](docs/README.md) says which file.
4. Run the checks for the part you changed.
5. Push, and open a pull request that says what changes for the person using the app. All three checks have to pass.

| Part | Checks |
| --- | --- |
| `reader/` | `dart format --page-width 120 .`, `dart analyze --fatal-infos`, `dart test -p vm,node` |
| `app/` | `dart format --page-width 120 .`, `flutter analyze`, `flutter test` |
| `server/`, `supabase/` | `npm run build`, `npm run typecheck`, `npm test` |

`npm run build` compiles the reader for the server. Run it again after changing `reader/`.

## Rules

- **No real data, anywhere.** Not in code, tests, pull requests, issues or screenshots. That means messages, names, amounts, account endings and email addresses. Invent them, and use `example.com` addresses.
- **No keys** in a file, an issue or a chat.
- **Product choices are Mahin's.** Open an issue and ask before building something new. Say which parts are your own suggestion.
- **New screens are drawn first** and coded after Mahin's yes. See [docs/design.md](docs/design.md).
- **No code for one bank.** The reader has to work on any bank's message.
- **When in doubt, ask in the Inbox.** A wrong total is worse than a question.
- **A new table** starts locked to its owner and needs a sample row in `test/privacy.test.ts`.
- **A migration that has been run is never edited.** Add a new one.
- **Only Mahin changes the live system.** See [docs/live-system.md](docs/live-system.md).
- **Keep it simple.** Mahin is learning Flutter from this code: short files, plain names, and comments that say why.

## Working with Claude Code

Run `claude` in this folder on any computer. It reads [CLAUDE.md](CLAUDE.md) by itself each time, so it starts with the same rules everywhere.

A long chat fills up, and what was only said there is lost. So:

- Use one chat for one task, and start a new one for the next.
- Begin with the task and the file to read, such as "Read docs/status.md, then fix the first known fault".
- Before ending, ask it to write new decisions into `docs/` and push.
