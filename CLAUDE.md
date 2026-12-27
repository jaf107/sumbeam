# Sumbeam

Personal finance app. It reads bank, card and wallet messages and turns them into one entry per real payment. Flutter app, Dart reader, TypeScript on Supabase. Mahin (`jaf107`) owns the product.

## Start here

- Read only what the task needs. `docs/README.md` says which file answers what.
- What is missing or broken: `docs/status.md`. Why something is the way it is: `docs/decisions.md`.
- Which file does what: `docs/how-it-works.md` and `app/README.md`.

## Never

- Never put real messages, names, amounts, account endings, email addresses or keys in code, tests, docs, issues or pull requests. Invent them.
- Never read entries or messages in the live Supabase project, test there or change it without Mahin's yes for that step. Never run `supabase db push` on it. Read `docs/live-system.md` before anything that touches it.
- Never write code for one bank.
- Never count card bill payments or moves between own accounts as spending or income, and never count a card's limit as money.
- Never let a sync, rebuild or merge undo what the person changed.
- Never edit a migration that was already run. Add a new one.

## Always

- When the reader isn't sure, raise an Inbox question. Accuracy comes first.
- Talk through product choices with Mahin before building, and mark your own suggestions as yours.
- Draw a new screen in the prototype and get Mahin's yes before coding it. Read `docs/design.md` before touching any screen.
- Nothing may jump when a choice changes. Add new screens to `app/test/nothing_moves_test.dart` and `app/test/every_device_test.dart`.
- Keep files short and names plain. Mahin is learning Flutter from this code.
- Work on a branch and open a pull request. Merge only when Mahin allows it, and only with every check green.

## Commands

Set up: `npm ci && npm run build`. Run `npm run build` again after changing `reader/`.

- Reader: in `reader/`, `dart format --page-width 120 .`, `dart analyze --fatal-infos`, `dart test -p vm,node`
- App: in `app/`, `dart format --page-width 120 .`, `flutter analyze`, `flutter test`. `flutter run -d chrome` starts it with invented data; the code is 123456.
- Server: `npm run typecheck`, `npm test`

Flutter is 3.50.4 and Node is 24, as in `.github/workflows/checks.yml`.

## Before the chat ends

The next session knows only what is in this repository. In the same pull request:

- a decision by Mahin goes into `docs/decisions.md`, and its rule into `docs/product/requirements.md`
- anything finished, missing or found broken goes into `docs/status.md`
- unfinished work is pushed, with what is left written in the pull request
