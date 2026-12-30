# What is in each version

What belongs in which version. It doesn’t say what is built; [status.md](../status.md) does.

**Version 1 records your money correctly. Version 2 plans the month and shows everything you own and owe. Version 3 holds the features that can wait.**

**Decided** means that Mahin asked for it or picked it. **Suggested** is open to cutting. [next-plans.md](next-plans.md) says how charts, currencies and sharing will work; where it places them is Claude's suggestion.

## Version 1: record it correctly

**Decided**

- An installed app for iPhone and Android. The web app comes first, and the iPhone app follows from the same code
- Reads bank emails first, with SMS as backup, in any message format
- Merges duplicate alerts for one transaction
- Leaves card bill payments and moves between your own accounts out of spending and income
- Asks in Inbox when it isn’t sure
- Subtracts what friends pay back from the shared bill, after asking
- Shows everything in taka
- A foreign purchase not yet charged in taka is estimated with the person's own rate, then the day's rate, which our server fetches each day (C34)
- Home shows the money you have now, split into Banks, MFS and Cash
- A chart of spending, income or both, for 7 days, 30 days or this month
- Category tiles sized by spending
- Yearly card fee waiver rules that anyone can set or override
- Coming up: rent, bills and salary with their dates
- Expected money, such as a salary or an investment payout, with an alert if it is late
- Simple investments: what went in and what it is worth now, typed by hand; monthly instalments don’t count as spending
- Themes: several templates to choose from, including neo-brutalist, with clearly different colours for income and spending
- Custom colours with a colour picker (Mahin said “maybe”)
- Everything kept on the person's device, locked
- Original message text is kept for 90 days
- Messages the app can’t read go to Inbox, with no AI in version 1
- Halal or Regular: the choice itself, interest kept apart until it is given away, Islamic accounts and cards, and a halal mark on investments

**Suggested**

- Provident fund, listed with investments
- Types of money in: salary, side income, gift, insurance claim, scholarship
- Mark an entry as lent or borrowed, so it isn’t counted as spending or income
- Import of past emails
- Balance checks that point out missing transactions
- Refunds linked to the original purchase
- Adding cash by hand
- Categories that learn from corrections
- Search, notes and tags, with the number and total of what a search finds
- An alert when a bank’s messages stop arriving
- Sign-in for sync only, app lock, data export and account deletion
- Light and dark mode

## Version 2: plan the month and see the whole picture

**Decided**

- Budgets for each category
- A locked backup file, and "Sync across devices" that our server can't read, with a way back in (passkey, passcode or recovery key) when every device is lost
- Net worth over time, including property, investments, bank loans and money owed between people
- Maturity value estimates for DPS, FDR and Sanchayapatra
- Stocks and gold, with live prices only if a reliable source exists
- Bank loans, with interest separated from repayment
- July to June tax summary
- Zakat calculator
- Sharing chosen accounts or budgets, starting with a spouse (needs sync, not worked out yet)
- Shared expenses and settling up: split it yourself, trips, a spouse, then groups ([plan](next-plans.md#4-sharing))
- The bank's markup over the day's rate on a foreign purchase (C35)
- Questions in plain language, such as “how much did I spend on food in Ramadan?”

**Suggested**

- Subscriptions found automatically, with price-rise alerts, as part of Coming up
- A trend for each category over 6 or 12 months, with its budget
- Money kept in another currency, such as an RFCD account or Payoneer, counted at the day's rate
- Receipt scanning (Mahin wants it planned; version 2 is a suggestion)
- Statement import (PDF and CSV) to fill gaps
- Weekly summary
- Voice entry in Bangla and English
- Full Bangla interface
- Home Screen widget
- Prize bonds, with an alert if one of the saved numbers wins a draw
- Things owned together, such as gold or prize bonds, counted once when two people share

**Suggested release order.** Version 2 is now the biggest version, so it is safer to release it in three parts:

1. **Planning:** budgets, category trends, subscriptions, the bank's markup, statement import and the weekly summary
2. **Whole picture:** net worth, property, investments, loans, money in other currencies, Zakat and the tax summary
3. **Sharing and extras:** splitting by yourself and trips first, then sharing with a spouse and with groups, plain-language questions, voice, receipts, Bangla and the widget

## Version 3: what can wait

**Decided**

- Card EMI tracking
- Savings goals: a target amount and date, such as Tk 50,000 for a trip by June, with progress shown
- Who owes whom: each loan with a person, what is left, and when it is due

**Suggested**

- Safe to spend, as an optional extra that is off by default. Some apps lead with a figure like this, but Mahin doesn’t find it useful.

## Halal and Regular options

Decided: the basics go into version 1 and Zakat into version 2. Details are in [Halal and Regular options](halal.md).

## Other countries

Decided: groundwork only, with no target country yet. New code never adds a fixed currency or time zone. [The plan](next-plans.md#3-getting-ready-for-other-countries) lists what is fixed to Bangladesh today.

## No version yet

- Other card conditions, such as monthly cashback minimums and welcome bonuses: suggested for later

## Where loans fit

Loans are best split across the versions, because each part solves a different problem.

1. **Version 1 keeps totals right.** Without a lent or borrowed label, lending Tk 5,000 looks like spending Tk 5,000.
2. **Version 2 counts loans in net worth,** next to property and bank loans.
3. **Version 3 tracks repayment.** It can reuse the expected-money alerts from version 1.
