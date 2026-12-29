# Decisions

What was decided and why, so nobody has to ask twice. Mahin decides about the product. A suggestion becomes a decision only when Mahin says so.

Add new rows at the top. When a decision changes, add a new row and leave the old one, marked as replaced.

## Decided by Mahin

| Date (2026) | Decision | Why |
| --- | --- | --- |
| 29 Dec | The iPhone's SMS setup is one page, "Send bank SMS to your Gmail", with four numbered steps (Automation, Message contains Tk with one more for টাকা, Send Email to your Gmail with the subject "Sumbeam SMS", Run Immediately) and Copy for the exact words. Someone who used the old key Shortcut is told to delete its automation, or each SMS comes twice. Without Gmail the steps wait for "Connect Gmail". After "Done, wait for one" the same page waits; after 3 minutes "Nothing arrived" is the main button, and an SMS that arrives shows with its account. The filter word is Tk, not TrxID as on 28 December. Mahin's words: "Approve all four". | Drawing approved. The old page offered a shared shortcut that doesn't exist, and said SMS go to our server |
| 29 Dec | The Inbox has "Choose" beside the count, to answer several questions at once. Choosing puts a tick at the left of each question and "Choose all" at the top of the list. A bar says how many are chosen and offers only the answers that all of them share, then "Later"; with none shared it says "No answer fits all. Open them one by one." After one answer, a notice offers "Same for N more from [shop]?" with Yes and Undo. Many answers at once go through the same code as one by hand, and Undo takes them all back. Mahin approved the drawing: "Approve all four". | On 28 December, 74 questions came from one removed account, and each needed its own tap |
| 29 Dec | Mahin approved the drawings of the private-mode screens: "Unlock your iPhone once" after a restart, and "Moving your money here" in four steps (unlock, before, progress, done). Mahin's words: "Approve all four". P24, P25. | A restart or the one-time move must not look like lost money, so each says what is happening and that the money is safe |
| 29 Dec | Two new built-in categories: Travel (hotels, flights, visas and tours, with a plane) and Donation (charity, with a coin over an open hand). Transport stays for rides and fuel. Mahin's words: "Add both". | In the review, a trip's hotel had no fitting category, and 4 donations went to "Something else" |
| 29 Dec | One entry can be split into parts, each with its own amount and category, and a part can be linked to another entry it belongs with. Example: one transfer to family held the monthly support and a passport cost. Mahin chose "Split and link" over "Split only". | One payment often covers two things, and a part can belong with another payment |
| 29 Dec | Shop names that are the same after the city, the area and the store number come off are one shop, without a question. Names that are only close, such as one letter apart, are asked about once in the Inbox. Mahin's words: "Ideally these should be merged no?", then "Agree" to this rule. | Mahin's review of 3 months of entries found one shop under several names, so each name needed its own category. A wrong merge would spread a wrong category, so close names are asked about |
| 29 Dec | A cost that the person's office pays back gets the label "Work" and is marked as paid back expected. When the office pays, the payment is joined to it as in C12, so it counts as no spending. Until then it shows as money the office owes, not as the person's spending. Mahin's words: "yes" to keeping work costs apart, then "sure" to this rule. | |
| 29 Dec | Payments for someone else in the household, such as a family member's fees, get a label of their own. Mahin's words: "will like a separate label type thing though, no?" | |
| 28 Dec | Bank SMS on the iPhone come in as email. A Shortcut automation sends each SMS with "TrxID" as an email to the person's own `+sumbeam` address, and the Gmail reader takes it in as an SMS. Our server never sees the SMS. This replaces P19 and G17. Mahin tried it first on his iPhone, and every test passed (locked phone, no internet, sender shown as "bKash"). Mahin's words: "start the branch". | The Gmail reader already runs on the device, so SMS need no second way in, and Apple Mail sends an email later when the phone has no internet |
| 28 Dec | Every backup moves to version 2: the locked backup file (P6, P12) and "Sync across devices" with its way back in (P2, P7, P9 to P12, P16 to P18). Version 1 keeps the data on the person's device only, locked. This replaces the backup and sync parts of the "Work like WhatsApp's locked backup" row below. Mahin's words: "move the cloud backup to v2", then "Both" when asked whether that meant the backup file, sync, or both. Sync stays in use for moving Mahin's own data (step 4), so his devices share it. Mahin's words: "Keep sync for my move". | |
| 28 Dec | Sync: when one device removes an entry or an account while another edits it, the removal wins. Mahin's words: "Yes to all". | Something the person removed must not come back |
| 28 Dec | The "Sync across devices" switch sits in the card about this device ("This computer" or "This phone"), above "Ask for a passcode". Mahin's words: "Yes to all". | Both are about this device |
| 28 Dec | A device already in asks "Add this computer?" before it lets a new one in. Mahin's words: "Yes to all". | |
| 28 Dec | The trip question remembers "No" in a new settings column, `not_trips`, added by the migration `20261228130000_not_trips.sql` (option A of three). Mahin's words: "Yes to all". | One column per meaning, like `not_monthly`. The other options were to keep "No" in `not_monthly` with a "trip:" prefix, or to not remember it |
| 28 Dec | Adding a device: "Add a device" on the old phone lists three steps: sign in on the new device, scan its QR code with this phone's camera, say yes here. The camera opens Sumbeam, which asks "Add this computer? It will see all your money." On the new device, "No other device? Use your recovery key" (or passcode) opens "Type your recovery key" with "Open my data"; a wrong one says "That key doesn't open your data." A passkey needs no page. The migration for sync was approved the same day. | Drawing approved by Mahin: "Yes to both" |
| 28 Dec | Shop names show in Title Case everywhere, and the saved name stays as it was. A name that mixes cases stays, a name the person typed stays, and a short all-capital word with no vowel stays in capitals ("KFC"). Mahin's words: "one is uppercase, lowercase etc. I don't like it. Can we make it conventional?" | Drawing approved |
| 28 Dec | "Sort your shops" is now "Pick categories", a step of "Finish setting up", with "Pick once, and every payment there gets it." While more than 5 shops have no category, the Inbox asks about none of them. With 5 or fewer, each has its own question, and no other shop takes an answered one's place. | Drawing approved. Mahin found "Sort your shops" confusing, and the set of shop questions looked random |
| 28 Dec | A tap on a bar at the top of a question opens that question. The bars keep the Inbox's order. Mahin's words: "why aren't these clickable?" | Drawing approved |
| 28 Dec | A shop question shows which message it came from, with "See it" to open the message. Mahin's words: "no information whatsoever. on how this came." | Drawing approved |
| 28 Dec | Activity and Pick categories have "Select", to give several entries or shops one category at once. Activity also gives them one label. Mahin's words: "We need to add multi select." | Drawing approved |
| 28 Dec | "Label a trip" picks one foreign currency and the dates, then lists the payments with a tick each, and labels the ticked ones. A payment that comes every month starts unticked. The Inbox asks "Were you on a trip?" when 3 or more payments in one foreign currency fall within 2 weeks, apart from monthly ones. "Label them" opens the page filled in, and "No" is remembered. | Drawing approved. Mahin pays for an online service in dollars each month, so a foreign currency alone isn't a trip |
| 28 Dec | On Home, the card with the entries of what is picked (a day, a tile or the period) comes first, and "Coming up" below it. The card keeps the room of all its rows, and says "No entries" when there are none, so "Coming up" never moves. | Mahin: when clicking through, the picked entries matter most, and what is coming doesn't change |
| 28 Dec | The sync setup asks for "A way back in": a passkey, a passcode or a recovery key, with "Lose every device and this, and nobody can bring your data back. Not even Sumbeam." A passkey is offered only where the device can lock data with one. The recovery passcode has at least 8 letters or digits. The recovery key page has "Download" next to "I wrote it down". A new device offers "No other device? Use your passkey" (or passcode, or recovery key), as the person picked. | Drawing approved. A downloaded key alone opens nothing without the sign-in, and 6 digits could be guessed offline from a stolen copy |
| 28 Dec | The passkey stays as a way back in when every device is lost (P17). The sync setup offers it next to the passcode and the recovery key on paper (P18). Mahin's words: "Passkey is nice. can we setup this?" | A passkey is kept by Apple or Google, so the person has nothing to remember or write down |
| 28 Dec | A credit card is added on two pages. The first asks which bank and says "Next". The second shows the bank, asks "Which card?" from the premium tiers, keeps any other name, and has "Not sure which card". Five digits or more in a name box turn the button off and ask to take the number out. "Visa", "Mastercard" or "Amex" typed as the bank is called the card type. | Drawing approved, after Mahin saw it again |
| 28 Dec | Work like WhatsApp's locked backup. The data lives on the phone, and Supabase only keeps locked rows and passes them between devices. To get the data back without a device, the person picks a passcode or a recovery key written on paper. If both are lost, the data is gone, and the setup says so plainly. Server mode is deleted after the one-time move of today's data. The web app joins by scanning a QR code with the phone. Known differences: an iPhone can't read SMS, so it has Gmail and typed entries; nothing checks Gmail while every device is off, and it catches up when the app opens (Android can also check in the background); the locked backup is in Supabase, not Google Drive or iCloud. Confirmed by Mahin in chat. | Mahin asked to combine what WhatsApp does |
| 28 Dec | The account pages show no card fees. "Which card?" offers only the premium tiers: Platinum, Signature, Infinite, Titanium, World and World Elite. Any other card name is kept as typed. | Fees change often and banks give special deals, so a stored fee would often be wrong |
| 28 Dec | Logos come from public images: the bank's site, its app icon, Wikipedia or press pages, even when not perfect. Only a bank's own brand is shown; otherwise the plain icon stays. Permission is asked only before other people use the app, and the letters are not sent now. Replaces the letter part of the row below. | Only Mahin uses the app now, and the plain icons looked broken |
| 28 Dec | Draw the missing logos by hand from each bank's own page. Draft a letter asking each bank for permission to show its logo. Mahin sends it himself. | The plain icon looked broken next to the others, and the logos need permission before anyone else gets the app |
| 28 Dec | Adding or editing an account asks the kind first, then offers a list of Bangladesh banks or MFS for that kind. A search word can be any part of the name or its short name, such as "ebl". A name not on the list is kept as typed. A card also asks "Which card?", and words typed besides the bank go there. | People typed names by hand, and a bank and its card are two accounts |
| 28 Dec | No sentence under the kinds. Only what a new kind does to the amount is said. | The lines told the person rules of the app and were noise |
| 28 Dec | The work around the matching (`server/ledger.ts`, `typed.ts`, `names.ts` and the SQL views) is rewritten in Dart beside the reader, not run as Postgres in the browser. | The phone apps need it in Dart anyway, and the device then runs one language |
| 28 Dec | The web app keeps the Google key itself, locked. When it opens, our server swaps the key for a one-hour pass and keeps nothing, and the browser fetches the emails from Google. | A web page can't hold the secret Google asks for, and the server then never sees an email |
| 28 Dec | "Sync across devices" is a switch in Privacy and security, above "Ask for a passcode", with "Add a device" below it. Turning it on asks once, "Sync your 1,240 entries?". A new device signs in and shows a QR code, with "No other device? Use your passkey". The old device asks "Add this laptop? It will see all your money." Signed-in devices stay in the card that is there now. | Drawing approved |
| 28 Dec | Everything is kept on the person's devices, locked. The setup asks nothing about it. "Sync across devices" in Settings is off at first, and our server can't read what it passes along. A new device joins by scanning a QR code with a device already in. Sumbeam's server stops reading once Mahin's data has moved. Until the iPhone app exists, the iPhone Shortcut's SMS are locked by the server the moment they arrive, with no readable copy kept. A paid plan may come later, and nothing is built for it now. Replaces the choice of 25 Dec. | With cloud sync, the owner of Sumbeam could read everyone's data. Two ways to keep data were also two systems to build |
| 28 Dec | "Last checked" with "Check now", and "Read a period again", in the Gmail card of Email and SMS. | Drawing approved. Emails that came late or were missed by older rules had no way in |
| 28 Dec | "Ask for a passcode" in Privacy and security, off at first, with "Change passcode" below it. "Forgot it? Sign out" on the lock page asks "Sign out of this phone?" first. | Drawing approved |
| 27 Dec | Settings opens with a few groups: Account, Email and SMS, Your money, Notifications, Appearance, and Privacy and security. Everything else is one tap further. | The one long list made no sense to go through |
| 27 Dec | The web app asks nobody for a passcode, neither in the setup nor when it opens. Whoever wants a lock can turn it on later. | Signing in already protects the account, and the passcode was only a cover on one device |
| 27 Dec | Every setup step has a way back that keeps the answers. After signing in, it leads to "You're signed in", with a way to use another account. | People had to start again |
| 27 Dec | On tablets and computers, "Add an entry" stands at the top of the side menu. | |
| 27 Dec | A receipt paid in cash, such as a ride, is asked about in the Inbox. | No bank writes about it, so it was missed |
| 27 Dec | One first page for everyone: the app moving on top, "Continue with Google" and "Continue with email" right below, no "Get started". After signing in, Sumbeam checks whether the account is new. One that exists opens Home, a new one is offered the setup. Drawing: [first-page.png](pictures/first-page.png). | Two pages before signing in had no value |
| 27 Dec | A new person can choose "Look around first" and set up later, or "Use another account". On a phone, a small link says how to add Sumbeam to the Home Screen. | |
| 27 Dec | A real service always shows its real icon, such as Google's and Gmail's, by that service's own rules. | |
| 27 Dec | Each answer has an icon and a colour for the total it changes. Related payments are suggested with a reason, and linked only by a tap. | Bland buttons were hard to understand |
| 27 Dec | The person picks the kind of money in, and can add their own kinds and labels. | There was no way to enter it |
| 27 Dec | A rise on a card is never income. The app asks if it was a refund or a paid bill. | |
| 27 Dec | Inbox questions become a to-do list with icons. The account comes first, and the history opens on a tap. | The first drawing had too much text |
| 27 Dec | Nothing on a page may jump when a choice changes. | Bad to use |
| 27 Dec | Check Gmail every three hours, and whenever the app opens. | Replaces every five minutes |
| 27 Dec | An account or entry shows why it was read that way: the message, with the words that were used marked. Once the text is deleted, only those words stay, encrypted. | There was no way to check it |
| 27 Dec | An account can be renamed, changed between bank and credit card, and merged. Merged ones can be separated at any time. | Names and kinds read from emails are often wrong |
| 27 Dec | A merged account keeps every ID a bank uses for it. Later messages about any of them go there. | Merges must survive a sync |
| 27 Dec | Never merge accounts only because the bank is the same. | They can be a debit account and a card |
| 27 Dec | Setup questions stay apart from the daily Inbox. The Inbox has filters. Setup is shorter. | The first reading raised dozens of questions at once |
| 27 Dec | The person picks from which day emails are read. | |
| 27 Dec | Real logos for banks, cards and wallets, in their own colours, the theme's or the person's. | |
| 27 Dec | New screens go into the prototype first, and are coded after a yes. | |
| 27 Dec | Google sign-in now, Apple with the iPhone app, Facebook later. | Apple's membership costs $99 a year |
| 26 Dec | Claude may merge its own pull requests for Mahin, once every check passes. | Mahin reads the code afterwards |
| 26 Dec | The live database holds Mahin's real data for now. | Replaces the rule for two projects until others join |
| 26 Dec | Web app first, installed on the iPhone. The iPhone app follows. All versions share one database and work the same. | |
| 26 Dec | Sign in by email with a 6-digit code and no password. Google or Apple can be linked later. | |
| 26 Dec | Build with Flutter. | Mahin wants to learn it, so the code stays easy to follow |
| 26 Dec | The server is Supabase only, with a few small functions. The reader is written once, in Dart. | One reader always gives one answer |
| 26 Dec | Version 1 uses no AI to read messages. What can't be read is asked. | Privacy |
| 26 Dec | Message text is kept for 90 days. | |
| 26 Dec | Matches for salary, bills and moves between own accounts are confirmed by the person. Only card bill payments come off by themselves. | Confirming is preferred to automatic marking |
| 26 Dec | Without internet, people see saved entries and can add new ones. Other changes wait. | |
| 26 Dec | Halal basics in version 1, Zakat in version 2. | |
| 26 Dec | Everything first planned for version 3 moves to version 2. Version 3 keeps card EMI, savings goals and who owes whom. | |
| 26 Dec | "Safe to spend" is not the centre of version 2. | Not found useful |
| 25 Dec | Each person chooses cloud sync or phone only. Phone only comes before anyone else uses the app. Replaced on 28 Dec. | |
| 25 Dec | Themes and own colours are in version 1. | |
| 25 Dec | "Coming up", expected money and simple investments are in version 1. | |
| 25 Dec | Home shows the money you have, split into Banks, MFS and Cash, without what you owe. | |
| 25 Dec | Three tabs. Inbox is at the top right, only when something waits. | It crowded the bar |
| 25 Dec | Yearly card fee rules work for any card, and the person's own rule always wins. | Employer deals differ |
| 25 Dec | What friends pay back comes off the purchase, after asking. | |
| 25 Dec | Read email first and SMS too, with no code for one bank, and show everything in taka. | |
| 25 Dec | The name is Sumbeam, at sumbeam.app. | "Sum" and "sunbeam". The .com belongs to someone else |

## Suggested, not decided

These are Claude's ideas. Some are built already, so they can be tried. Any of them can still be cut.

- **Built:** refunds are always asked about, even when only one purchase fits.
- **Built:** the app icon.
- **Built:** clearer names. Accounts are called what the bank calls itself in its emails, shops lose the city, phone number and web address, a transfer shows the person, and paying a card says "bill". "Why it's here" keeps the bank's own words.
- **Built:** receipts paid in cash are asked about for 14 days, so a long search of old mail doesn't fill the Inbox. Only the total, the cash line and the date are kept.
- **Built:** on Months, "What changed" stands after the totals.
- **Built:** for a card with a separate dollar limit, count about, at the last known rate, then correct it when the dollar bill is paid. `~৳` marks such an amount.
- **Built:** one screen that sorts past spending by shop, biggest first. The Inbox offers it when more than five shops wait.
- **Built:** a count stands beside the Inbox's name, in place of the Swipe button.
- **Built:** the first page's picture uses invented shops, plays three of them once and stops, and stands beside the sign-in in a wide window. An account that exists opens Home without the "Everything is back" page, and says so when Google was just connected to it.
- **Built:** after signing in, Back stops at "You're signed in". Signing in again goes through "Use another account", which signs out first.
- **Built:** what "Check now" found is a notice, not words on the row, so the row stays one line and nothing moves on a small phone.
- **Not built:** sign out on a computer after 15 minutes away.
- **Not built:** version 2 comes out in three parts. See [versions.md](product/versions.md).
