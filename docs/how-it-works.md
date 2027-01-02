# How Sumbeam works

Banks already tell people about every payment by email or SMS. Sumbeam reads those messages and turns them into one entry per real payment. When it isn't sure, it asks in the Inbox and never guesses.

## From a message to an entry

1. **A message arrives.** `server/sync.ts` fetches it from Gmail, or `server/sms.ts` takes in an SMS.
2. **It is cleaned.** `reader/lib/src/email.dart` makes plain text of an email and hides long numbers.
3. **It is read.** `reader/lib/src/read.dart` finds the amount, direction, shop, date, balance and account ending. Login codes, offers and personal messages are dropped here and never saved. Anything uncertain is listed in `doubts`.
4. **It is saved.** The text goes into `messages`, encrypted by `server/seal.ts`. What was read goes into `readings`.
5. **Everything is matched again.** `server/ledger.ts` gives all of the person's readings to `reader/lib/src/ledger.dart`, which uses `match.dart`. That merges alerts about one payment, pairs moves between the person's own accounts, compares balances and raises questions. The Dart code decides what to save, and `server/ledger.ts` only reads and writes the rows, so a device can run the same code later.
6. **The result is saved.** `entries`, `balances` and `questions` are rebuilt. What the person changed is in `corrections`, which a rebuild never touches.
7. **The app loads it.** `app/lib/loading/` turns the rows into what the screens show. `app/lib/saving/` sends back what a tap changed.

Step 5 can run any number of times with the same result. That is why a better reader also improves old entries, for as long as their text is kept (90 days).

## Rules that must never break

- **No code for one bank.** The reader has to work on a message from a bank it has never seen.
- **Moves aren't spending.** Card bill payments and moves between own accounts are neither spending nor income.
- **A card's limit is not money.** The "available balance" in a card's message is its limit.
- **Merge only on strong evidence.** Otherwise ask.
- **The person's changes win.** No sync, rebuild or merge may undo a correction, a new name or a merge.
- **Each person is alone.** The database itself refuses to show one person's rows to another.

## Which file to open

| To change | Open | Test it in |
| --- | --- | --- |
| The tables, views, saving and rebuild on the device | `app/lib/local/` | `app/test/local/`, and `test/device_parity.test.ts` with `app/test/local/parity_test.dart`, which check that the device saves the same as the server |
| How a message is understood | `reader/lib/src/read.dart` | `reader/test/read_test.dart` |
| Duplicates, transfers, balances, questions | `reader/lib/src/match.dart` | `reader/test/match_test.dart` |
| What refunds and paybacks do to a purchase | `reader/lib/src/totals.dart` | `reader/test/totals_test.dart` |
| Fetching from Gmail | `server/sync.ts`, `server/google.ts` | `test/gmail.test.ts` |
| Answering the app's calls on the device (`ON_DEVICE`) | `app/lib/local/device_calls.dart`, `device_gmail.dart`, `device_sms.dart` | `app/test/local/device_calls_test.dart` |
| Fetching from Gmail on the device | `app/lib/local/gmail_reader.dart` | `app/test/gmail_reader_test.dart` |
| Card bills that come as a PDF: opening, keeping and checking each line (CC18) | `app/lib/local/statements.dart`, `check_statements.dart`, `reader/lib/src/statement.dart`, `app/lib/loading/statement_questions.dart` | `app/test/local/statements_test.dart`, `app/test/statement_questions_test.dart`, `reader/test/statement_test.dart` |
| A way back in when every device is lost: the data key, locked with a passkey, a passcode or a recovery key, and its copy in `locked_keys` | `app/lib/recovery/`, `keepWayBack` in `app/lib/server/real_server.dart` | `app/test/recovery_test.dart`, `app/test/real_server_test.dart` |
| The server stops reading for a person whose data moved (`moved_off_server`, `410 moved`), and later deletes what it could read | `supabase/migrations/20270101120000_moved_off_server.sql`, `hasMoved` in `server/db.ts`, `server/routes.ts`, `server/sms.ts` | `test/moved_off_server.test.ts` |
| Sync across devices: which rows travel, finding what changed and merging the other devices' changes | `app/lib/sync/merge.dart`, and `syncNow` in `app/lib/local/device_calls.dart` | `app/test/sync/merge_test.dart`, `app/test/sync/sync_test.dart` |
| The backup file: locking it, what is in it, and filling an empty device from it | `app/lib/backup/`, `app/lib/local/backup_on_device.dart`, `bringBack` in `app/lib/local/device_calls.dart` | `app/test/backup/` |
| Adding a device: the QR code's one-time key, the old phone sending the data key, and "No other device?" | `app/lib/sync/hand_over.dart`, `new_device_page.dart`, `add_device.dart`, and `needsAdding` to `useDataKey` in `app/lib/server/real_server.dart` | `app/test/sync/add_device_test.dart`, `app/test/sync/new_device_page_test.dart` |
| Handing Google keys to the web app (`/finish` with `keep: 'device'`, `/pass`) | `server/routes.ts`, `server/google.ts` | `test/pass.test.ts` |
| Getting and renewing Google keys straight from Google in the iPhone and Mac apps (PKCE) | `app/lib/local/google_keys.dart` | `app/test/local/google_keys_test.dart` |
| What a rebuild saves | `reader/lib/src/ledger.dart`, `reader/lib/src/typed.dart` | `reader/test/ledger_test.dart`, `reader/test/typed_test.dart`, `test/gmail.test.ts`, `test/typed.test.ts` |
| Reading and writing the rebuilt rows | `server/ledger.ts`, `server/typed.ts` | `test/gmail.test.ts`, `test/typed.test.ts` |
| Names of shops, people and banks | `reader/lib/src/names.dart`, `reader/lib/src/account_names.dart`, `server/names.ts` | `reader/test/names_test.dart`, `reader/test/account_names_test.dart`, `test/gmail.test.ts` |
| Shop names that are only close: "Are these one shop?" (C31) | `reader/lib/src/same_shop.dart`, `_sameShop` in `app/lib/loading/read_questions.dart`, `sameShopAnswers` in `server/ledger.ts` | `reader/test/same_shop_test.dart`, `app/test/loading_questions_test.dart`, `test/device_parity.test.ts` |
| SMS | `server/sms.ts` | `test/sms.test.ts` |
| Tables and who may read them | a new file in `supabase/migrations/`, then `UPDATE=1 node --test test/device_columns.test.ts` so the device knows the new columns | `test/privacy.test.ts`, `test/device_columns.test.ts` |
| Reminders the phone makes: what is planned, planning again after a change, and the first-time sheet | `app/lib/notify/` | `app/test/reminders_test.dart` |
| Splitting an entry into parts (T13): the parts, "Goes with", and the Inbox question when the parts are too much | `app/lib/money/split.dart`, `app/lib/entries/parts_page.dart`, `app/lib/entries/link_page.dart`, `Part` in `app/lib/money/entry.dart` | `app/test/split_test.dart` |
| Lent and borrowed, and work costs the office pays back: what is owed, linking a payback, and the Inbox's payback question | `app/lib/money/loans.dart`, `app/lib/entries/what_was_it.dart` | `app/test/loans_test.dart`, `app/test/work_costs_test.dart` |
| Closed cards: `accounts.status` `closed` keeps every entry counting, unlike `removed`, and asks once about a purchase after closing | `app/lib/accounts/close_card.dart`, `AccountRow.closedAt` and `_closedCards` in `reader/lib/src/ledger.dart` | `app/test/closed_card_test.dart`, `reader/test/ledger_test.dart`, `test/gmail.test.ts` |
| A screen | its folder in `app/lib/` | the test with the same name in `app/test/` |
| Saving and loading as a whole | `app/lib/saving/`, `app/lib/loading/` | `app/test/whole_trip_test.dart` |

After improving the reader, raise `readerVersion`. Saved messages are then read again the next time entries are matched.

## Words we use

| Word | Meaning |
| --- | --- |
| Entry | One real payment, whatever number of messages told about it |
| Reading | What the reader found in one message |
| Tail, or ending | The last digits of an account or card, the only part we keep |
| Taka cost | What a foreign purchase really took from the balance |
| Payback | A friend returning their share of a bill |
| Coming up | Bills and money that are expected but haven't happened |
| You have | Money in banks, wallets and cash, without limits, investments or expected money |
| MFS | A mobile wallet, such as bKash or Nagad |
| DPS, FDR | A monthly savings plan and a fixed deposit |
| Poisha | A hundredth of a taka. All money is stored in whole poisha (`amount_minor`) |
