# Technical plan

Mahin accepted this plan on 26 December 2026. It holds the rules behind the build, numbered K, F, D, G and J. [how-it-works.md](how-it-works.md) describes what was built from it. **Decided** rows are Mahin’s decisions. **Required** rows come from a law, a store rule or Mahin. **Suggested** rows are open to cutting.

## Changed since it was accepted

| Rule | Now |
| --- | --- |
| G5, J1 | There is one Supabase project, and it holds Mahin’s real data. It must be split in two before anyone else joins. See [live-system.md](live-system.md). |
| J3 | The web app is served by Cloudflare Workers as plain files, not by Pages. There is no public page yet. |
| K3, F2 to F4, G3, G4 | Since 28 December the reader runs only on the person's devices, and our server never reads (requirements P1 to P19). Each device finds duplicates after a sync. The Gmail key stays on the device. Until Mahin's data has moved, the old server reading still runs for Mahin. |
| G1, G11 | Google can be linked to an email account. Supabase also links a sign-in by itself when the confirmed email is the same. Apple comes with the iPhone app. |

Sumbeam is one Flutter app with one message reader, which runs on the person's devices. What the app must do is in the [version 1 requirements](product/requirements.md). Rows marked Suggested can be cut.

## 1. What it is built with

|  | Choice | Status |
| --- | --- | --- |
| K1 | Build the app with Flutter, for iPhone, Android, tablets and the web. | Decided |
| K2 | Run the server side on Supabase only. | Decided |
| K3 | Write the message reader once, in Dart, and use it on both the phone and the server. | Decided |
| K4 | Keep the code simple enough for someone learning Flutter to follow. | Decided |

The whole reader is tested both as Dart and as the JavaScript the server runs.

Three things still need a trial on real phones: the iPhone Shortcut, reading SMS on Android, and the glass bottom bar. Flutter’s own glass style is [still being made](https://flutter.dev/blog/decoupling-material-cupertino).

## 2. How the parts fit together

Each device reads the emails itself. With sync, our server passes locked changes between the person's devices and can't read them.

A web app can’t read SMS. On the iPhone, an automation in Apple’s Shortcuts app can [start when a message arrives](https://support.apple.com/en-au/guide/shortcuts/apdd711f9dff/ios), [run without asking](https://support.apple.com/guide/shortcuts/add-automations-apdfbdbd7123/ios) and send the text on as an email to the person's own Gmail (P22). The Gmail reader then takes it in, so our server never sees it. Tried on Mahin's iPhone on 28 December 2026 with a real bKash SMS, a locked phone and no internet: every test passed.

### The iPhone Shortcut for SMS

It needs Apple Mail with the person's Gmail account in it, because Shortcuts sends email through Mail. Mail can stay hidden, with notifications off and Fetch New Data on Manual.

The setup page (`app/lib/setup/shortcut_page.dart`) shows these steps, with Copy for the exact words.

1. In Shortcuts, Automation, **+**, **Message**. Filter: Message contains `Tk`. Run Immediately, so it doesn't ask first.
2. For Bangla SMS, a second automation the same way, with Message contains `টাকা`.
3. **Text**, with only the trigger's Sender in it. Without this step the Sender can reach the email as a contact, not as words, and the sender is lost. Not tried on a phone yet.
4. **Send Email**, to the person's own Gmail (their own contact card, because the action may not take a typed address), from that Gmail, subject `Sumbeam SMS`. The body has these first lines, each with the trigger's field after it, and Current Date set to ISO 8601:
   ```
   From: [Text]
   At: [Current Date]
   Message: [Content]
   ```
   Here `[Text]` is the result of step 3. Save as Draft off, Show Compose Sheet off.
5. Optional, in Gmail on a computer: a filter on the subject `Sumbeam SMS` that skips the Inbox.

`reader/lib/src/forwarded_sms.dart` reads these emails. An `At:` time later than the email, or more than 7 days before it, is not believed, and the email's own time is used. A sender without letters is dropped, as in `server/sms.ts`. One automation per word, with words that don't overlap, so that one SMS sends one email. If an SMS still arrives twice, the TrxID or the balance joins the two into one entry.

|  | Rule | Status |
| --- | --- | --- |
| F1 | Keep one server project with a few small functions, not many separate services. | Decided |
| F2 | Show the same screens for both choices. Only where the entries are kept changes. | Decided |
| F3 | With cloud sync, check for duplicates on the server, so an email and an SMS from different phones still become one entry. | Decided |
| F4 | Keep an encrypted copy on the phone with cloud sync too, so the app opens without internet. | Decided |
| F5 | Put no amount or shop name in a notification sent from the server, because it passes through Apple or Google. | Decided |
| F6 | Without internet, show saved entries and let the person add new ones, which sync later. Other changes wait until the phone is online. Phone only can change everything offline. | Decided |
| F7 | Let the person change or delete a new entry that hasn’t synced yet, because it exists only on that phone. | Decided |

## 3. Database

### What it stores

| Kind of record | What it holds |
| --- | --- |
| Accounts | Name, type, last digits, Islamic or not, open, closed or removed |
| Confirmed amounts | Each balance, its date, and whether it was typed or from a message |
| Messages | The bank’s text, with long numbers cut to four digits |
| What was read | Amount, shop, date and account from each message |
| Entries | Money out, money in and transfers |
| Your corrections | What the person changed on an entry |
| Categories and shops | Categories, and the one each shop belongs to |
| Inbox questions | The question and its answer |
| Expected money and bills | Salary, payouts and repeating bills |
| Card bills and fee rules | Amount due, due date and how the yearly fee is waived |
| Investments | What was put in and each value typed |
| Settings and devices | Halal or Regular, notifications and signed-in devices |
| Gmail connection | The address and when it was last read. The key is in a separate vault. |

### Rules

|  | Rule | Status |
| --- | --- | --- |
| D1 | Store money in whole poisha, so totals never drift from rounding. | Decided |
| D2 | Tie every record to one person, and have the database itself refuse anyone else. | Decided |
| D3 | Keep what was read apart from the message text, so entries stay when the text is deleted after 90 days. | Decided |
| D4 | Keep the person’s corrections apart too, so reading messages again never overwrites them. | Decided |
| D5 | Keep a deleted entry for 30 days so it can be brought back, then erase it. Remember only that its message was handled. | Decided |
| D6 | Use the same layout on the phone and the server, so moving between cloud sync and phone only loses nothing. | Decided |
| D7 | Take the home currency, the time zone and the number format from one place. New code never adds a fixed `'BDT'` or Dhaka time. Existing ones are listed in [next-plans.md](product/next-plans.md#3-getting-ready-for-other-countries). | Decided |

## 4. Security

The requirements say what must be protected. These rules say how.

|  | Rule | Status |
| --- | --- | --- |
| G1 | Sign in with email, Apple or Google. Someone who started with email can link Apple or Google to the same account later. List signed-in devices, and let the person sign any of them out. | Decided |
| G2 | Encrypt the entries on the phone, with the key in the phone’s own secure storage. | Decided |
| G3 | Let only the server use the Gmail key. The app and the web page never receive it. | Decided |
| G4 | Encrypt message text a second time, with a key kept outside the database. A stolen copy of the database then doesn’t reveal the messages. | Decided |
| G5 | Keep a separate test project with invented data. Claude builds and tests there, and doesn’t open the real one without Mahin’s permission. | Decided |
| G6 | Before each release, test that one person can’t reach another’s records, and scan for exposed keys and unsafe packages. | Decided |
| G7 | Turn on two-step sign-in for Supabase, GitHub, Google, Apple and the domain. | Decided |
| G8 | Limit repeated requests, so nobody can guess or flood their way in. | Decided |
| G9 | Write down what to do after a leak: replace every key, disconnect Gmail and tell the people affected. | Decided |
| G10 | Have an outside expert test the security before anyone but Mahin uses the app. | Decided |
| G11 | For email sign-in, send a one-time code instead of asking for a password. Link Apple or Google only while the person is signed in, and never merge two accounts by themselves. | Suggested |

| G12 | Keep the data on each device as one locked file, as the web app already does in the browser (`app/lib/kept/`). Move to SQLite only if one file gets too slow. | Suggested |
| G13 | Give each person one random key for their data, made on their first device. Our server never receives it. | Suggested |
| G14 | Hand the key to a new device through the QR code: the new device shows a one-time public key, and the old one sends the person's key back locked with it. | Suggested |
| G15 | Also lock the person's key with the passcode or the recovery key the person picked (P18), and keep that locked copy on our server. A passkey (its PRF value) is another way in (P17). | Suggested |
| G16 | Store synced data as locked changes, one row per change, with only the owner, a device and a time readable. Each device merges changes itself, and a change the person made is never undone by a sync. | Suggested |
| G17 | Lock each SMS from the iPhone Shortcut with the person's public key the moment it arrives, keep only the locked copy, and let the next device that opens take it in. | Replaced by P22 |

G5 matters because Claude is connected to the Supabase account now. Without it, Claude could read real entries while building.

## 5. Hosting and domain

|  | Rule | Status |
| --- | --- | --- |
| J1 | Keep the server on Supabase in Mumbai, with one project for real use and one for testing. | Decided |
| J2 | Use Supabase’s free plan while only Mahin uses the app, and move to the paid plan before anyone else joins. | Decided |
| J3 | Put the web app and a public page on Cloudflare Pages, apart from the server. | Decided |
| J4 | Use sumbeam.app for the public page and the web app. Mahin registered it at Cloudflare, where J3 already puts both. | Decided |
| J5 | Check every change on GitHub before it can be released. | Decided |

The free plan [has no automatic backups and pauses after a week without use](https://supabase.com/pricing). The paid plan keeps daily backups for seven days.

The public record shows sumbeam.app registered at Cloudflare on 26 December 2026, paid until 26 December 2027. Someone else owns sumbeam.com.

### What it costs

| Item | Cost | When |
| --- | --- | --- |
| Supabase, free plan | $0 | During Mahin’s own test |
| Supabase, paid plan | [From $25 a month](https://supabase.com/pricing) | Before others join |
| Apple Developer membership | [$99 a year](https://developer.apple.com/help/account/membership/program-enrollment/) | To keep the app on an iPhone |
| Google’s yearly security check | About [$500 to $6,000](https://gladistechnologies.com/guides/google-casa-security-assessment/), by one guide | Before others connect Gmail |

Google Play also charges to open an account. A new personal account must [test with 12 people for 14 days](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) before a public launch.
