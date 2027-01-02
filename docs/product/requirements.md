# What version 1 must do

Mahin accepted every section on 26 December 2026. Pull requests may refer to a rule by its number, such as C10. Change a rule here in the same pull request that changes the code, and say who decided it.

This is what version 1 must do, not what is finished. [status.md](../status.md) lists what is still missing.

## Changed since it was accepted

| No. | Now | Since |
| --- | --- | --- |
| S15, G1 | Email with a 6-digit code, or Google. Apple comes with the iPhone app, and Facebook after that. | 27 December |
| C13 | A refund is always asked about, even when only one purchase fits. This is how it was built; Mahin hasn’t confirmed it. | 26 December |
| Email timing | Gmail is checked every three hours, and when the app is opened. The five minutes below no longer apply. | 27 December |
| Checking by hand | Email and SMS says when Gmail was last checked, with "Check now". "Read a period again" reads the last 7, 30 or 90 days, or from a day, but never before the day emails are read from. It skips saved emails, so nothing counts twice, and what the person changed or deleted stays. | 28 December |
| N15, N16 | The web app comes first, installed on the iPhone’s Home Screen. Phone, tablet and computer layouts are all built. | 26 December |
| T5, T10 | The person can add kinds of money in, and labels such as a trip, each with an icon. | 27 December |
| C16 | A rise on a card is never income. The app asks if it was a refund or a paid bill. | 27 December |
| A2 | The first reading adds the accounts it finds by itself. Later ones wait under “Finish setting up”. | 27 December |
| P1 to P20 | Rewritten: everything stays on the person's devices, sync is a choice, and our server never reads. See section 1. Replaces the choice between cloud sync and phone-only. | 28 December |

## 1. Security and privacy

Sumbeam can read alerts about money, but it can never move money. It keeps as little as it can, and each person can take their data out or delete it.

- **From Gmail:** the app reads the emails on the person's device. Login codes, offers and personal mail are thrown away.
- **From SMS:** the app sorts them on the phone. Login codes and personal messages never leave it.
- **Kept on the person's devices, locked:** entries (amount, shop, date and account), transaction messages with long numbers cut to four digits, and the Gmail key. That key can only read.

### Where the data is kept

Everything stays on the person's devices. Whoever wants it on more devices turns on "Sync across devices", and our server passes along only what it can't read. Sync and the locked backup come in version 2; version 1 keeps the data on the device only. The server is in Mumbai, India, so people in Bangladesh must agree to their locked data being kept abroad.

Until Mahin's own data has moved, Sumbeam's server still reads Gmail for Mahin. [live-system.md](../live-system.md#moving-off-server-reading) has the plan.

iPhone decides when a closed app may run, and [Apple promises no schedule](https://developer.apple.com/forums/thread/685525). Email entries there mostly appear when the app is opened. Android allows a check [every 15 minutes at most](https://docs.expo.dev/versions/latest/sdk/background-task/).

| No. | The app must | Status |
| --- | --- | --- |
| P1 | Keep everything on the person's device by default, locked. Ask nothing about it in the setup. | Decided |
| P2 | Offer "Sync across devices" in Settings, off at first. Lock everything on the device before it leaves, so our server can't read it. | Decided, version 2 |
| P3 | Without sync, need no sign-in and send nothing about the person or their money to our server. On the apps (not the web), "Start without an account" on the first page; a guest connects Gmail straight to Google, with no sign-in, gets one Inbox reminder after 30 entries or 14 days, and can add an account or delete everything. | Built, 31 December |
| P4 | Keep the entries and the Gmail key locked on the device. | Required |
| P5 | Check email whenever the app opens and whenever the phone allows it. Show when it last checked. | Required |
| P6 | Offer a locked backup file, so a lost phone without sync doesn't mean lost history. It opens only on a device without entries, so nothing is written over. | Built, 1 January |
| P7 | Let the person turn sync on or off at any time. | Decided, version 2 |
| P8 | Use the same message reader on every device, so the same messages give the same entries. | Decided |
| P9 | Say why a feature needs sync when someone without it reaches it. | Decided, version 2 |
| P10 | When sync is turned on, upload the existing history only after the person agrees. | Decided, version 2 |
| P11 | When sync is turned off, ask whether on all devices or only this one. On all devices, delete the server copy only after this device has everything. Every device keeps what it has. | Built, 1 January |
| P12 | Lock the backup with a password the person chooses. Say plainly that nobody can reset it, and ask for a new one in the Inbox 30 days after the last, only while sync is off. | Built, 1 January |

When the app opens after a delay, it has to catch up on email first:

| No. | The app must | Status |
| --- | --- | --- |
| P13 | Show the catch-up as it happens, for example “Reading 4 new bank emails”, and add each entry as it is found. | Decided |
| P14 | Mark the totals as still updating until it finishes, but let the person use the app meanwhile. | Decided |
| P15 | If the check can’t finish, say so, show when it last worked and offer to try again. | Decided |
| P16 | Add a device by having it show a QR code, which a device already in scans with its camera. Both show the same 6 digits, made from the whole link, and the device already in asks first: "Does it show 482 913?", "Add it only if it does. It will see all your money." Anyone can send such a link, so nothing goes without that check, and the device already in takes a link only in the 10 minutes after "Add a device" was opened on it. In the iPhone and Mac apps, "Add a device" opens the in-app scan; each opening starts a new 10 minutes, and at 10 minutes the scan closes with "The scan stopped after 10 minutes". On the web, "Add a device" shows three steps that point to the app, and "No app?" points to the new device's way back in. | Decided, version 2 |
| P17 | When every device is lost, open the synced data with a passkey (Face ID or fingerprint), kept by Apple or Google. | Decided, version 2 |
| P18 | In the setup of sync, let the person pick a passkey (P17), a passcode or a recovery key to write on paper, as WhatsApp's locked backup does. Say plainly that if every way is lost, nobody can bring the data back, Sumbeam included. | Decided, version 2 |
| P19 | Until the iPhone app exists, take the iPhone Shortcut's SMS on our server, lock each one at once with a key only the person's devices hold, and keep no readable copy. Say so in the privacy text. | Replaced by P22 |
| P20 | In the web app, keep the Google key in the browser, locked. Let our server only swap it for a one-hour pass, keep nothing and never fetch an email. The iPhone and Mac apps get and renew the key straight from Google (Google's iOS client, PKCE, no secret), so no server of ours sees it. | Decided; apps built 1 Jan 2027 |
| P22 | On the iPhone, let a Shortcut send each bank SMS on as an email to the person's own Gmail, and read it with the other emails. Take only an email the person's own account sent, with the subject "Sumbeam SMS". Keep it as an SMS, at the time the SMS came. | Decided |
| P21 | Say where devices differ: an iPhone can't read SMS, so it has Gmail and typed entries; nothing checks Gmail while every device is off, and the app catches up when it opens; Android can also check in the background. The Android app connects no Gmail until it has its own Google client, and says to reconnect a stopped one at sumbeam.app. | Decided |
| P22 | When one device removes an entry or an account while another device edits it, keep it removed on every device. | Decided |
| P23 | Put the "Sync across devices" switch in the card about this device, above "Ask for a passcode". | Decided |
| P24 | After a restart, while the iPhone keeps Sumbeam's key closed, show "Unlock your iPhone once" as a whole page, never a banner over Home. It leaves by itself once the key can be read, and never makes or replaces a key. | Decided |
| P25 | Show the move of the person's money onto the phone on one page, "Moving your money here", in four steps: unlock, before (keep Sumbeam open and the phone unlocked), progress, done. Only the words and the middle change; the bar, its line and Cancel keep their places. While downloading, the line says "Downloading…" without a count. | Decided |
| P26 | Start the move only from "Move your money here" in Privacy and security, shown only on a device that keeps everything and has none of the data yet. The app never offers the move by itself. Ask for the passcode first only when the person has one. | Decided |
| P27 | A shared entry carries only its amount, date, description and split. It never carries the bank, the account ending or the message text. | Decided, version 2 |
| P28 | Build each feature for the iPhone and Mac apps first, and for the web after. A part an app doesn't have yet is never clickable there: hide it, or show it off with a short reason such as "Not in this app yet". Never send the person to the web app for it. | Decided |

### Messages the app can’t read

Version 1 sends no message to an AI company. The person fills in what the app couldn’t read.

| No. | The app must | Status |
| --- | --- | --- |
| S25 | Ask in the Inbox when a bank message can’t be understood. Never guess, and never send it to AI. | Decided |

### What the app must do

**Decided** rows are Mahin’s decisions. **Required** rows come from a law, a store rule or Mahin. **Suggested** rows are open to cutting. **Open** rows wait for a screen to be reviewed or for an answer from Mahin.

#### Collecting

| No. | The app must | Status |
| --- | --- | --- |
| S1 | Read Gmail only. Never send, change or delete an email. | Decided |
| S2 | Never save login codes (OTPs). | Decided |
| S3 | Sort SMS on the phone. Personal messages never leave it. | Required |
| S4 | Save an email only if it is a transaction or a card bill. Forget the rest straight away. | Decided |
| S5 | Before reading email or SMS, say what is read, why, how long it is kept and where. The person can say no, or stop later. | Required |
| S6 | Never ask for a full card number, PIN, CVV or bank password. | Decided |

#### Keeping

| No. | The app must | Status |
| --- | --- | --- |
| S7 | Cut account, card and phone numbers to the last four digits before saving a message. | Decided |
| S24 | Keep the text of a bank message for 90 days, then delete it. The entry stays, and so do the few words that were used, encrypted. | Decided |
| S26 | When an email's text is gone, its why page offers "Open in Gmail". Gmail is asked only for the email's Message-ID, which is never saved. No row for an SMS, or when Gmail can't say where the email is. | Decided |
| S8 | Lock every row to its owner inside the database. Check this automatically before each release. | Decided |
| S9 | Encrypt everything while it travels and while it is stored. Keep the Gmail key only on the person's devices. | Required |
| S10 | Never sell data, use it for ads or train AI on it. | Required |
| S11 | Let nobody at Sumbeam read a person’s messages, except with their permission, for a security problem or when the law demands it. | Required |
| S12 | Keep amounts, names and message text out of error reports and usage statistics. | Decided |
| S13 | Treat the Halal or Regular choice as sensitive, because it can reveal religion. Ask for clear consent and use it for nothing else. | Required |
| S14 | Use only invented or masked data in tests and designs. | Decided |

#### Opening the app

| No. | The app must | Status |
| --- | --- | --- |
| S15 | For sync, sign in with email, Apple or Google. Someone who started with email can link Apple or Google to the same account later. | Decided |
| S16 | Let the person lock the app with Face ID, a fingerprint or a six-digit passcode. In the web app it is off until they turn it on, and the lock page has a way to sign out. A face or finger added or removed in the device's settings turns Face ID off until the person turns it on again. | Decided |
| S17 | After five wrong passcodes, ask sync users to sign in again. Make the others wait longer after each wrong try. | Decided |
| S18 | Hide amounts in lock screen notifications and in the list of recent apps. | Decided |
| S19 | With sync, let the person remove a lost phone from another phone. | Open |

#### Leaving, and when something goes wrong

| No. | The app must | Status |
| --- | --- | --- |
| S20 | Let the person download all their entries. | Decided |
| S21 | When Gmail is disconnected, stop reading and delete the key at once. Keep the entries. | Decided |
| S22 | Offer account deletion inside the app. Remove everything from the live system at once, and from backups within 30 days. Wipe the copy on each device too. | Required |
| S27 | Ask for a fresh code from the account's email before deleting the account, so a stolen sign-in alone can't delete it. A guest has no email: they delete everything on the device with no code. | Built, 29 December |
| S23 | If data leaks and could cause harm, tell the authority and the people affected. | Required |

### Before other people can use it

- **Google’s approval is likely to fit, but isn’t certain.** Its [list of allowed Gmail uses](https://developers.google.com/workspace/workspace-api-user-data-developer-policy) includes apps that report on information in emails for the user’s benefit, so apply under that group. Its examples are travel plans and parcels, not money. It applies even though only the device reads the email. Ask Google early, because email is the main way in.
- **A security check every year.** Google [requires it](https://support.google.com/cloud/answer/13465431) for apps that read Gmail [through a server](https://developers.google.com/identity/protocols/oauth2/production-readiness/restricted-scope-verification). Google doesn’t say whether an app that reads Gmail only on the device is free of it. [One guide](https://gladistechnologies.com/guides/google-casa-security-assessment/) lists prices from about $500 to $6,000.
- **A registered company.** Apple [says](https://developer.apple.com/app-store/review/guidelines/) apps in financial services, or apps that need sensitive information, should come from a company and not one person.
- **Google Play’s approval for SMS.** It [allows](https://support.google.com/googleplay/android-developer/answer/10208820) budget apps to read SMS after a review.
- **A Bangladeshi lawyer’s check.** The Personal Data Protection Act 2026 is likely to cover this app, and its detailed rules are not all out yet.
- **Adults only (suggested).** Anyone under 18 would need a parent’s consent.

### Where the rules come from

- S3: [Google Play’s SMS policy](https://support.google.com/googleplay/android-developer/answer/10208820), for Android. Doing the same on iPhone is suggested.
- S9, S10 and S11: [Google’s Gmail data policy](https://developers.google.com/workspace/workspace-api-user-data-developer-policy). The separate vault is suggested.
- S22: [Apple’s guideline 5.1.1(v)](https://developer.apple.com/app-store/review/guidelines/). The 30 days for backups is suggested.
- S5, S13 and S23: Bangladesh’s data protection law, read through [the 2025 ordinance](https://www.dpo-india.com/Resources/Privacy_Regulations_in_Asia_Pacific_Countries/Bangladesh-Personal-Data-Protection-Ordinance,2025%28Ordinance.No.61-2025%29.pdf) and [a law firm’s guide to the 2026 Act](https://trw.co/bangladesh-data-protection-law-2026/). The Act’s own text has not been checked. Telling the people affected is suggested.

## 2. Capturing transactions

Each real payment appears once, with the right amount, and anything doubtful is asked instead of guessed.

1. Does the message say that money moved? If not, there is no entry: it is a code, an offer or a bill.
2. Is that payment already here? If so, the message joins the entry that is there.
3. Is it between the person’s own accounts? If so, they confirm that it is a transfer.
4. Is everything clear? If so, it is saved in Activity. If not, it is asked in the Inbox.

A first version of the reader and matcher was tested on real messages. On 36 emails it had never seen, it read 34 correctly, and the two mistakes were then fixed. Few SMS were in that test, and no real Bangla message has been tested yet.

### Reading

| No. | The app must | Status |
| --- | --- | --- |
| C1 | Read a transaction message from any bank, card or wallet, with no rules written for one bank. | Decided |
| C2 | Use email first, with SMS as backup. | Decided |
| C3 | Listen to both all the time, so nothing is missed when one of them fails. | Decided |
| C4 | Start with the last 90 days of emails, and of SMS on Android. iPhone can’t share old SMS. | Decided |
| C5 | Read messages in English and Bangla. | Decided |
| C6 | Never count a declined payment, a bill or an offer as spending. From a card bill, take only the amount due, the minimum payment and the due date. | Decided |

### Joining and sorting

| No. | The app must | Status |
| --- | --- | --- |
| C7 | Merge duplicate alerts for one payment into one entry. | Decided |
| C8 | Keep two equal payments separate when the balance dropped twice. Ask when there is no balance to check. | Decided |
| C9 | Treat card bill payments and moves between the person’s own accounts as transfers, not spending or income. | Decided |
| C10 | When the same amount leaves one own account and reaches another within three working days, ask the person to confirm before marking it as a transfer. | Decided |
| C11 | Treat cash from an ATM as money moved to Cash, not spending. | Decided |
| C33 | Treat cash paid into an account as money moved from Cash. When the bank's message names who paid it in, ask "Who paid in this cash?": "Me, from my cash" keeps the move; "Someone else" makes it money in under that name. | Decided |
| C12 | When a friend pays back their share, ask, then subtract it from that purchase. Each answer says what it does to the totals in words, and a message shows beside the entry it is about. | Decided |
| C13 | Subtract a refund from the purchase it belongs to. Ask if several fit. | Decided |
| C14 | Show everything in taka. | Decided |
| C15 | For a foreign purchase, use the real drop in the taka balance. If there is none, show an estimate until the bill is paid. | Decided |
| C34 | Estimate a foreign purchase's taka with the person's own recent rate in that currency, then the day's rate, then the fixed table. An own rate from more than 30 days before the purchase still comes before the fixed table when no day's rate is kept within 7 days of it. Our server fetches the day's rate once a day from a public source, with nothing about any person in the request. Mark the estimate `~৳` until the bank's taka arrives. | Decided |
| C35 | When the bank's taka for a foreign purchase arrives, show how much it was over the day's rate, in taka and as a percentage. | Decided, version 2 |
| C31 | Treat shop names that are the same without the city, the area and the store number as one shop. Ask once when two names are only close: branches whose last word is a place or a number, or one word one letter apart (5 letters or more, never a digit). Never across a business word or names with different categories. "Same shop" gives the names one name and its category; "Different shops" also stops the automatic join. | Decided |
| C28 | Ask about any receipt that says it was paid in cash. After a yes it is spending from Cash. A receipt paid any other way is left to the bank’s message, so it never counts twice. | Decided |
| C27 | Show names from messages in Title Case, everywhere they appear, without changing the name the server keeps for the entry. Calm a name that is partly in capitals too. Keep a name that mixes cases otherwise, a name the person typed, and short all-capital words without a vowel. | Built |

### Checking

| No. | The app must | Status |
| --- | --- | --- |
| C16 | Compare each balance a bank states with the one the app expects. Ask about any gap. | Decided |
| C17 | Notice when a balance goes back up by exactly a recent charge, and ask if it failed. Banks may send no message for this. | Decided |
| C18 | Never count a card’s unused limit as the person’s money. | Decided |
| C19 | Say so when a bank’s messages stop arriving: ask in the Inbox when a bank with at least 6 days of messages has been quiet for 3 times its usual gap, and at least 7 days. One question per bank and way (email or SMS). "I didn't use it" waits for a new quiet spell; "Stop asking" and removed accounts never ask. | Decided |

### Asking and correcting

| No. | The app must | Status |
| --- | --- | --- |
| C20 | Send doubtful entries to the Inbox. | Decided |
| C21 | Leave a doubtful entry out of the spending and income totals until it is answered, and show how much is waiting. The account balance still follows the bank. E15 and T3 are the exceptions. | Decided |
| C22 | Let the person undo any answer. | Decided |
| C23 | Remember answers, so the same question about the same shop or account isn’t asked again. The confirmations in C10 and E6 still happen each time. | Decided |
| C24 | Never overwrite something the person corrected. | Decided |
| C25 | Show which message an account or entry came from, with the words that were used and what each one decided. Once the text is deleted, show those words. | Decided |
| C26 | When an entry was added by hand and a message about it arrives later, join them. | Decided |
| C27 | Show shop names in Title Case without changing the saved name. Keep a name that mixes cases, a name the person typed, and short all-capital words without a vowel. | Decided |
| C28 | Ask for every shop's category on one page, "Pick categories", in "Finish setting up". Keep shop questions out of the Inbox while more than 5 shops wait. | Decided |
| C29 | Let the person pick several entries or shops and give them one category, or several entries one label. | Decided |
| C30 | Let the person label payments, such as a trip: one foreign currency and the dates, with each payment shown to untick, and monthly payments unticked at the start. Ask in the Inbox when 3 or more payments in one foreign currency fall within 2 weeks, apart from monthly ones and groups that already have a labelled payment, and remember a "No". Ask "Were you on a trip?" only when the payments are in 2 or more of Food, Transport, Travel, Shopping, Household and Fun; otherwise ask "Do these go together?". Started from Activity, fill in the group the Inbox would ask about, or else the latest currency and today. Only foreign money for now; taka groups come later. | Decided |
| C36 | Give each label its own page: what it cost less refunds with the same label, without loans and work costs (T6, T12), its dates and its entries. A search in Activity that names a label shows the label as one row above the days. | Decided |
| C32 | Let the person choose several Inbox questions and give them one answer that all of them share, exactly as if each was answered by hand. After one answer, offer the same for the other open questions from that shop. Undo takes all of them back. | Decided |

### How good it must be

These are suggested targets for a two-week trial on real messages:

- No wrong total. A doubtful amount may be asked about, but never shown as certain.
- After the first month, about one Inbox question a day at most. The first month has more, because every shop is new.
- A new bank email becomes an entry when the app opens, and on Android also in the background.

## 3. Accounts and totals

“You have” is the money in the person’s bank accounts, mobile wallets and cash. It never includes a card’s limit, money that hasn’t arrived, or an amount the app isn’t sure about.

### Accounts

| No. | The app must | Status |
| --- | --- | --- |
| A1 | Hold bank accounts, cards, mobile wallets such as bKash, and cash. | Decided |
| A2 | Find accounts from messages, and ask which ones belong to the person. | Open |
| A3 | Let the person add any other account by hand. No wallet is assumed, because not everyone has bKash. | Decided |
| A4 | When a message matches an account added by hand, join them. Ask if unsure, and never create a second one. | Decided |
| A5 | Let the person close an account and keep its past entries. | Decided |
| A18 | Let the person remove an account they added by sliding its row. | Decided |
| A19 | Offer “Remove account” after tapping the row too, and Undo after either way. | Decided |
| A20 | If the account already has entries, ask whether to close it and keep them, or delete both. | Decided |
| A21 | Never bring a removed account back by itself. If a new message about it arrives, ask once. | Decided |

### Amounts

| No. | The app must | Status |
| --- | --- | --- |
| A6 | Start from the last balance the bank stated, then add and subtract the entries since. | Decided |
| A7 | Show when each amount was last confirmed, and whether it came from a message or was typed. | Decided |
| A8 | Let the person correct an amount. If it goes down, offer to record the gap as spending. | Open |
| A9 | Ask once a week how much cash the person has. Record any missing amount as cash spending after they confirm. Let them turn this off. | Decided |
| A23 | When adding or editing an account, ask the kind first, then offer the banks or MFS of that kind in Bangladesh. Keep any name that isn't on the list. Use the list only on these pages, never to read messages. | Decided |
| A26 | When a new card number comes from a sender that already writes about one of the person's cards, the app asks whether it is the same card, and never guesses. "Same card as [card] ••[digits]" (up to three) on the new card's row in Starting amounts merges it, as Edit account does. Undo brings both back. Decided by the moderator for Mahin, 29 December 2026. | Decided |
| A25 | Never ask for a full card or account number, a PIN, a CVV, an expiry date, a bill password, or a card photo with its number showing. A name box with five digits or more cannot be saved. | Decided |
| A24 | The account pages never show card fees. "Which card?" offers only premium tiers (Platinum, Signature, Infinite, Titanium, World, World Elite), and keeps any other name as typed. | Decided |
| A22 | If the person has more cash than expected, ask whether it came from an account, came from someone, or just needs correcting. | Decided |

### Totals

| No. | The app must | Status |
| --- | --- | --- |
| A10 | Show “You have” at the top of Home, split into Banks, MFS (mobile wallets) and Cash. | Decided |
| A11 | Keep card dues and bills out of that number, and show them separately. | Decided |
| A12 | Leave out an account whose amount is unknown, and say so beside the total. | Decided |
| A13 | Show investments on their own line, outside “You have”. | Decided |
| A14 | Show spending and income for 7 days, 30 days or this month. | Decided |
| A15 | Count a card purchase on the day it was made, not the day the bill is paid. | Decided |
| A16 | Let the person tap any total to see the entries behind it. | Decided |
| A17 | Show the same total for the same period on every screen. | Decided |

Card dues and fees, expected money, bills and investments each get their own rules in later sections.

## 4. Credit cards

The person always sees what they owe on each card, when to pay it, and how close they are to avoiding the yearly fee. The [card fee plan](card-fees.md) has the examples and the bank rules behind the fee part.

### What you owe

| No. | The app must | Status |
| --- | --- | --- |
| CC1 | Show what the person owes on each card: everything spent and not yet paid, never the limit. | Decided |
| CC2 | Show the latest bill apart from newer spending, with its due date. | Decided |
| CC3 | Show the full bill first. Show the minimum payment smaller, and say that paying only that can bring interest. | Decided |
| CC4 | If the bill message has no due date, ask once and use the same day each month. | Built |
| CC5 | When a card payment arrives, take it off what is owed. Say how much is left if it was only part of the bill. | Decided |
| CC6 | Remind the person 5 days and 1 day before the due date, only if the bill isn’t fully paid. | Decided |
| CC7 | Count card fees, VAT and interest as spending, each under its own name. | Decided |
| CC18 | If the bill comes as a PDF, read it on the phone. Open a locked one by itself only with the card’s last four digits or a password the person typed, kept on that phone only. Otherwise say the bill has arrived and ask for the password, or the amount and due date. Never ask for the full card number. | Built |
| CC25 | Keep each statement PDF with its card, on the phone only, and open it on a tap. | Built |
| CC26 | Check each statement line against the card’s entries. Ask in the Inbox about a line with no entry, an entry with another amount, and an entry inside the statement’s days that it doesn’t have. Never ask about an entry the person typed or changed. A card payment line pairs with the bank’s move out first. | Built |
| CC27 | Keep a bill the person typed. When its statement says another total, ask which is right. | Built |

### Limit and picture

| No. | The app must | Status |
| --- | --- | --- |
| CC19 | Let each card say how its limit works: one limit, or taka and dollar parts. Guess it from the messages, and ask when not sure. | Built |
| CC20 | On a card with two parts, count each part apart, and count a move from the taka part to the dollar part as a move inside the card. | Decided |
| CC21 | Show the limit, what is used and what is left on the card's page only, never in "You have" or what is owed. Show money paid over what was owed as extra on the card. | Built |
| CC22 | Show a picture of the card: the bank's sample picture, a drawn card, or the person's own photo with the number covered and kept only on the device. A card with no bank picture starts as a drawn card. | Built |
| CC23 | Let the person close a card. Keep it in what is owed, with its bill reminders, until it reaches ৳0; then list it under "Closed cards". Count a purchase after closing, ask once whether the card is open again, and never open it again without the person. | Decided |
| CC24 | When the bank's amount left and what is owed disagree with the limit by the same gap twice, ask whether a charge or payment is missing. | Built |

### Avoiding the yearly fee

| No. | The app must | Status |
| --- | --- | --- |
| CC8 | Work for any card, with rules the person can write or change. Their own rule always wins. | Decided |
| CC9 | Cover yearly fees only in version 1. | Decided |
| CC10 | Support a target of purchases, amount spent or reward points, or no fee at all. A card can have two ways, and either is enough. | Decided |
| CC11 | Allow “Not sure” for any answer. Without a fee date, show the count and no deadline. | Decided |
| CC12 | Count shop, online and foreign purchases. Leave out cash withdrawals, fees, interest, bill payments, refunded purchases and money added to bKash. | Decided |
| CC13 | Let the person include or leave out any purchase, or correct the count. | Decided |
| CC14 | Say “Target reached by our count”, and only say “waived” once the bank or the person confirms it. | Decided |
| CC15 | Show the fee beside what is left to spend, and never push the person to spend more to avoid it. | Decided |
| CC16 | Remind the person about 60 days before the year ends if they are falling behind, and again at 14 days. | Decided |
| CC17 | If the fee is charged after the target is reached, say so and suggest asking the bank to reverse it. A reversal cancels the fee and isn’t income. | Decided |

## 5. Expected money and bills

“Coming up” shows money that should arrive, such as salary or a payout, and bills that must be paid. None of it changes “You have” until it really happens.

### Coming up

| No. | The app must | Status |
| --- | --- | --- |
| E1 | Show expected money and bills in their own section, apart from “You have”. | Decided |
| E2 | Let the person expect any money on a date or after a period: salary, a payout, a maturity or anything else. | Decided |
| E3 | Accept “not sure” for the day or the amount. | Decided |
| E4 | Notice salary and repeating bills in past entries, and ask before adding them. | Decided |
| E5 | Let the person add, change, skip once or stop any of them. | Decided |

### When it happens

| No. | The app must | Status |
| --- | --- | --- |
| E6 | When an entry clearly matches something expected, ask the person to confirm before marking it as arrived or paid. Card bills follow CC5. | Decided |
| E7 | Ask when the amount is only close, or when a balance rises with no message. | Decided |
| E8 | If salary is different, ask whether that is the new amount from now on. | Decided |
| E9 | For a payout, count only the extra as income. The money put in is a move. | Decided |
| E10 | Count a bill once, even when it is paid by card. | Decided |
| E15 | While E6 waits for an answer, keep salary and bills in the totals, because the money has moved. Leave a payout out of income until it is answered. | Decided |
| E16 | Don’t call something late or unpaid while its question is waiting. | Decided |

### Alerts

| No. | The app must | Status |
| --- | --- | --- |
| E11 | Tell the person when expected money is late, and ask what happened: not yet, arrived, a new date, or not coming. | Decided |
| E12 | Tell the person when expected money arrives. | Decided |
| E13 | Remind the person 1 day before an unpaid bill. Card bills follow CC6. | Decided |
| E14 | Let the person turn off each kind of alert. | Decided |

## 6. Investments

The person can track every investment they have, such as a mutual fund with a monthly instalment or a farm project that pays out at the end. Version 1 keeps this simple: what was put in, what it is worth now, and what came back.

### Keeping track

| No. | The app must | Status |
| --- | --- | --- |
| I1 | Include simple investment tracking in version 1. | Decided |
| I2 | Let the person add any investment by hand: a fund, DPS, farm project, shares or something else. | Decided |
| I3 | Show for each one what was put in, what it is worth now, and the difference. | Decided |
| I4 | Until a value is typed, show only what was put in and say the value hasn’t been checked. | Decided |
| I5 | Ask once a month for the new value of each investment that can change, and show when it was last checked. Let the person turn this off. | Decided |

### Money going in

| No. | The app must | Status |
| --- | --- | --- |
| I6 | Count money put in as moved, not spent. | Decided |
| I7 | Notice a repeating payment that looks like an investment, and ask. | Decided |
| I8 | Show the next instalment in Coming up. | Decided |

### Money coming back

| No. | The app must | Status |
| --- | --- | --- |
| I9 | When an investment has an end date, expect its payout in Coming up. E6 and E9 then apply. | Decided |
| I10 | If less comes back than was put in, ask whether more is coming or the rest is lost. | Decided |
| I11 | Show a loss on the investment itself, not as everyday spending. | Decided |
| I12 | Never count a change in value as income. Only money that arrives can be income. | Decided |
| I14 | A provident fund is an investment of its own kind ("PF"). Its monthly amount (the person's share plus the employer's) is taken from the salary before it reaches the bank, so no message shows it: the person types it once, with the last statement's amount and its month. Each month after that month adds it, on the day a tracked salary arrives (none in a month it didn't come), or on a chosen day when no salary is tracked. Nothing is spending or income, and no account changes. "Stop adding each month" keeps the fund. Decided by the moderator for Mahin, 29 December 2026. | Decided |
| I13 | Keep a finished investment and its result, and let the person stop tracking one without losing its entries. | Decided |

### Not in version 1

Net worth, property, gold, stock details, and maturity estimates for DPS and FDR are planned for version 2. Live prices follow only if there is a reliable source.

## 7. Halal and Regular

Each person chooses Halal or Regular. Both record the same money, and account balances always match the bank. Halal keeps interest out of income and helps the person give it away. The [Halal and Regular design](halal.md) has the examples and sources.

### The choice

| No. | The app must | Status |
| --- | --- | --- |
| H1 | Offer both Halal and Regular. | Decided |
| H2 | Include the Halal basics in this section in version 1. Zakat waits for version 2. | Decided |
| H3 | Ask once during setup, with nothing chosen beforehand and a “Decide later” option. Until the person chooses, it works as Regular. | Decided |
| H4 | Let the person change it at any time in Settings without losing entries. | Decided |

Section 1 already covers asking for consent, because the choice can reveal religion.

### Interest received

| No. | The app must | Status |
| --- | --- | --- |
| H5 | Always show interest the bank adds. Regular counts it as income. | Open |
| H6 | In Halal, leave it out of income and add it to “Interest to give away”. The account balance still includes it. | Decided |
| H7 | Make interest to give away stand out until it is given, not appear as a plain row. | Decided |
| H8 | Let the person mark it as given, or pick a payment they already made. Giving it away isn’t spending. | Decided |
| H9 | If the message doesn’t say whether it is interest or halal profit, ask once and remember the answer for that account. | Decided |

### Accounts, cards and investments

| No. | The app must | Status |
| --- | --- | --- |
| H10 | Let the person mark an account or card as Islamic. Its profit then counts as income, and its fees aren’t called interest. | Decided |
| H11 | In Halal, point out interest charged on a card. It still counts as spending, because the money is gone. | Decided |
| H12 | In Halal, let the person mark each investment as halal, not halal or not sure. | Decided |

### What the app must not claim

| No. | The app must | Status |
| --- | --- | --- |
| H13 | Give no religious rulings. The person decides what is halal. | Decided |
| H14 | Have a qualified scholar review Halal before a public launch, and not call itself “Shariah-compliant” before that. | Decided |

## 8. Entries and categories

Every entry gets a category, and the person can correct anything. The app learns from each correction, so the same mistake doesn’t come back.

### Categories

| No. | The app must | Status |
| --- | --- | --- |
| T1 | Give each spending entry a category by itself when it knows the shop. | Decided |
| T2 | Learn from corrections. Use the new category for that shop from then on, and offer to change its past entries. | Decided |
| T3 | Ask once for each new shop it can’t sort. Until then, count the entry as “Not sorted”. | Decided |
| T4 | Let the person add, rename and remove categories. Entries in a removed one move to a category they pick. | Decided |
| T14 | Start with these categories: Food, Shopping, Bills, Transport, Health, Household, Fun, Gifts, Family, Learning, Travel, Donation and Other. | Decided |
| T15 | Use these meanings. Food: eating out. Household: the home the person lives in, with its groceries. Family: relatives who live elsewhere. Bills: repeating charges and bank fees. Gifts: for another person, labelled with whom. When asking about a new shop, offer Food first. | Decided |

### Special kinds of money

| No. | The app must | Status |
| --- | --- | --- |
| T5 | Label money in as salary, side income, gift, insurance claim, scholarship or other. | Decided |
| T6 | Let the person mark an entry as lent or borrowed, so neither it nor its return counts as spending or income. A payback in parts takes off what is still owed. When money comes from the same person and fits what is owed, the Inbox asks whether it is a payback. Home or Months shows "Owed to you" and "You owe". | Built |
| T12 | Let the person mark a cost as work, to be paid back by the office. Until the office pays, show it as money owed, not as spending. Join the office's payment to it as in C12. Ask about money in that is no more than what the office owes, unless the person gave it a kind such as Salary; one payment pays the oldest costs first. What the office won't pay becomes spending on the cost's day. | Built |
| T13 | Let the person split an entry into parts, each with its own amount and category, and link a part to any other spending, however old. The parts add up to the entry: the entry's own category holds the rest, and each part counts in its own category. Only spending that is not a loan can be split. A rebuild, a sync or a merge keeps the parts and links, and the parts are never trimmed without asking. | Built |

Tracking who owes whom comes in version 3.

### Adding and correcting

| No. | The app must | Status |
| --- | --- | --- |
| T7 | Let the person add an entry by hand, and warn if the same amount is already there that day. | Required |
| T8 | Let the person change the amount, date, shop, category or account of any entry, or delete it, with Undo. | Decided |
| T9 | Never bring back a deleted entry when the same message is read again. | Decided |
| T10 | Let the person add a note and tags to an entry. | Decided |
| T11 | Search by shop, amount, category, account, note, tag or date. | Decided |

## 9. Screens, devices and notifications

Home answers “what do I have, and where did it go?” at a glance. The prototype (see [design](../design.md)) shows how each screen looks; this section only lists what must be true of them.

### Screens

| No. | The app must | Status |
| --- | --- | --- |
| N1 | Show the Inbox button at the top right only when something needs an answer. Otherwise, keep Inbox in the profile. | Decided |
| N3 | Show the biggest spending day at a glance, with spending, income or both. | Decided |
| N4 | Show category tiles sized by amount. Tapping one shows what is inside. | Decided |
| N5 | Keep the layout still when the period or the number of tiles changes. | Decided |
| N6 | Keep Home uncrowded, with nothing on it that isn’t useful. | Decided |
| N7 | Show Activity by day, with each day’s total standing out. | Decided |
| N8 | Offer a Months page with the full picture of a month. | Open |
| N9 | Make a selected option obvious. | Decided |
| N23 | Open Settings with a few groups that fit on one screen. Everything else is one tap further. | Decided |

### Look

| No. | The app must | Status |
| --- | --- | --- |
| N10 | Offer several ready-made themes, including a neo-brutalist one. | Decided |
| N11 | Give spending and income clearly different colours in every theme. | Decided |
| N12 | Never rely on colour alone. Also use a plus sign or words. | Decided |
| N13 | Offer light and dark, and let the person pick their own colours. | Suggested |
| N14 | Work with larger text and with screen readers. | Decided |

### Devices

| No. | The app must | Status |
| --- | --- | --- |
| N15 | Work as an installed app on iPhone and Android. | Decided |
| N16 | Have layouts made for tablets, and a web app. | Open |
| N17 | Offer the web app to everyone. It keeps its own locked copy, and with sync it shows the same entries as the phone. | Decided |
| N18 | Open without internet and show the last saved entries. The web app may need a connection. | Decided |
| N19 | Be in English in version 1. It still reads Bangla messages. | Decided |
| N22 | On the web, sign the person out after a period without use, and leave nothing in the browser after signing out. | Suggested |

### Notifications

| No. | The app must | Status |
| --- | --- | --- |
| N2 | Send one summary a day of Inbox questions, only when there are some. Bill reminders and expected money that arrives or is late are sent on their own. | Decided |
| N20 | Let the person choose the time of that summary, and turn off each kind of notification. | Decided |
| N21 | Tell the person when Gmail or SMS stops working, because entries would be missed. | Decided |
| N24 | Make reminders on the phone or Mac, never on our server: bills 1 day before (card bills also 5 days before, CC6), money that is late, the Inbox once a day, and a bank that goes quiet (off unless turned on). Ask with Sumbeam's own sheet first, and ask the system only after "Allow". On the web, keep the switches and say that reminders work in the phone and Mac apps. | Decided |
| N25 | On a wide screen, show Settings at the bottom of the side menu with the sign-in email. Let a computer make the menu narrow, and keep that choice on the device. Put Sign out at the bottom of Settings, and show actions that end or remove something in red. | Decided |
| N26 | On a computer, in the wide layout, let a question beside the Inbox be answered with keys: 1 to 9 for the answer in that place (each tile shows its digit), ↓ and ↑ for the next and earlier question, L for Later, ⌘Z on a Mac or Ctrl+Z elsewhere to undo the last answer, and ? or a "?" button for a small window that lists the keys. | Decided |
| N27 | On a phone, hide the bottom bar on Settings, the Inbox, Months and every page opened from them, since they are not tabs; fade it with the page and keep its place, so nothing moves. On an iPhone, let every page opened above another go back with a swipe from anywhere on it, except a page that would lose typing or must not be left by mistake. | Decided |
| N28 | Write taka amounts with lakh and crore commas, such as ৳2,00,000, everywhere, also while an amount is typed. | Decided |
