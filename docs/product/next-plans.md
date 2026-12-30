# Plans for charts, currencies and sharing

How four features will work from end to end, and in which version each part comes. Written on 30 December 2026, after Mahin compared Sumbeam with Splitwise, a bill-splitting app.

Mahin decided three things: a daily exchange rate with the bank's markup, groundwork only for a global launch, and the sharing rule P27. Mahin asked Claude to fit the rest into the [version plan](versions.md), so every version placement here is Claude's suggestion until Mahin says otherwise. Nothing here is built.

## 1. Charts, search and repeating payments

**What exists.** Home shows spending and income for 7 days, 30 days or this month (A14), the biggest day (N3) and category tiles (N4). Months has a running chart. Activity has search (T11). Coming up finds salary and bills (E1 to E16). "The full picture of a month" (N8) is still open.

| Part | How it works | Version |
| --- | --- | --- |
| Months page | Income, spending, what was saved and the top categories, compared with the month before. Closes N8. | 1 |
| Search total | A search shows how many entries it found and their total, such as "12 entries · ৳8,400". | 1, suggested |
| Category trend | One category over 6 or 12 months, with its budget line over the bars. | 2, part 1 |
| Net worth line | Net worth over time. | 2, part 2 |
| Plain-language questions | They use the same search underneath. | 2, part 3 |

**Repeating payments use one model.** Bills, salary, investment instalments and subscriptions are all "expected" rows in Coming up. Subscriptions don't get a model of their own.

- The app asks "Is this a monthly payment?" when the same shop takes about the same amount (within 10%) every 7, 30 or 365 days (within 3 days), 3 times.
- When the price goes up, the Inbox asks "[Shop] now costs ৳X more. Is this the price from now on?", as E8 does for salary. Version 2, part 1, with "Subscriptions found automatically".
- Coming up shows "Subscriptions: ৳X a month".

## 2. Payments in another currency

**What exists.** Every entry keeps its own currency and amount, and its cost in taka (`taka_minor`). C15 uses the real drop in the taka balance. The reader has a fixed table of rates (`_usualRates` in `reader/lib/src/match.dart`), corrected by the person's own payments. Cards with taka and dollar parts (CC19, CC20) and trips (C30) are decided. Balances count only taka (`currency = 'BDT'` in the balance views).

1. **Read.** The currency and the amount in the message are saved as they are, and never changed.
2. **Find the cost in taka** (C34). Use the first that exists:
   1. the taka the bank charged: the balance drop, or the line on the bill;
   2. the rate of the person's own recent payments in that currency;
   3. the day's rate, which our server fetches once a day from a public source, with nothing about any person in the request;
   4. the fixed table.
3. **Mark an estimate** as `~৳` until the bank's taka arrives. Then replace it. Undo still works, and the person's own change always wins.
4. **Show the markup** (C35). When the bank's taka arrives: "Your bank charged ৳120 (2.4%) over the day's rate." Version 2, part 1.
5. **Show both amounts.** Totals are in taka. An entry page shows "$20.00 · ৳2,540". A trip shows its own currency, with the total in both.
6. **Money kept in another currency**, such as a card's dollar part, an RFCD or ERQ account, Payoneer or Wise, keeps its balance in that currency. "You have" adds it at the day's rate, marked `~`. Version 2, part 2.
7. **Splitting on a trip** uses the trip's currency. Settling up uses the rate the payer really paid.

New parts: a `rates` table (day, currency, rate, source), one daily job on the server, and balance views that read every currency. Each is a new migration.

## 3. Getting ready for other countries

Mahin decided: groundwork only, with no target country yet (D7 in the [technical plan](../technical-plan.md)). Every new country also needs its banks' messages read, so a first market should be one where banks send SMS and email.

What is fixed to Bangladesh today:

| What | Where | What another country needs |
| --- | --- | --- |
| Home currency | `_home = 'BDT'` in the reader, `'BDT'` as the database default, the column `taka_minor`, C14 | A home currency for each person |
| Decimals | Every amount has 2 | 0 for yen, 3 for Kuwaiti dinar |
| Grouping | ৳1,00,000 | 100,000 |
| Time zone | `_dhakaOffset` in the reader | The person's time zone |
| Tax year | July to June | April to March, or January to December |
| Lists | Banks and MFS of Bangladesh (A23), "Banks, MFS, Cash" (A10) | Kinds of account and banks for each country |
| Products | Sanchayapatra, prize bonds, DPS, card fee rules | Shown only where they exist |
| Words | Every string is typed in the code (N19) | String files, the "nothing moves" tests in each language, right to left for Arabic |

The groundwork: new code takes the currency, time zone and number format from one place, and never adds a new `'BDT'` or Dhaka time. The strings move into string files with the Bangla interface (version 2), which any later language needs too.

## 4. Sharing

Each step builds on the one before it. Who owes whom with due dates stays in version 3.

| Step | What the person gets | Our server | Version |
| --- | --- | --- | --- |
| Split it yourself | "Split" on any entry: equal, by shares or by amounts, between named people. The person's own part is spending; the other parts go to "Owed to you" (T13 parts with T6 labels). A page for each person shows what is left. A transfer to someone the person owes asks "Paying [name] back?", as T6 already asks for money coming in. | Not needed; names stay on the device | 2, part 3 |
| Trips | People on a trip label (C30). A summary at the end, "who pays whom" in the fewest payments, in the trip's currency. | Not needed | 2, part 3 |
| Share with one person | A space shared with a spouse. Both see the shared entries, with a usual split such as 50/50 or 60/40, also for repeating bills such as rent. | Needed, after sync | 2, part 3 |
| Share with a group | An invite link. A friend without the app sees a page they can read but not change. | Needed | 2, part 3 |

**How sharing stays private.** It works as sync does: our server passes along what it can't read.

- Each shared space has its own key. The app locks that key for each member.
- The server sees who is in a space, how many entries it has and when they changed. It never sees names or amounts.
- A friend's link carries the key after the `#`, a part the browser never sends to a server.
- A shared entry carries only its amount, date, description and split (P27).
