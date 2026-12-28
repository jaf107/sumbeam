# Status

Last checked on 28 December 2026. Work in progress is in the [open pull requests](https://github.com/jaf107/sumbeam/pulls), not here.

**The web app is live at sumbeam.app, and one person uses it: Mahin.** It has the setup, Home, Activity, Accounts, Inbox, Months and Settings, on phones, tablets and computers. It reads Gmail and takes in SMS.

## Not built yet, but part of version 1

- The Android app. The code is shared, but it hasn't been built for or tried on a real phone.
- The iPhone app runs on Mahin's iPhone with the invented data (28 December 2026, free Apple ID, so it must be installed again from the Mac every 7 days; `app/README.md` says how). An iPhone app can't read SMS, so bank SMS still come through the iPhone Shortcut. It keeps the sign-in in the iPhone's Keychain (`app/lib/lock/kept_here_phone.dart`), and it uses the usual keyboard for digits, because iOS 27 crashes when its number pad opens with SwiftKey installed. The other parts that need the phone itself do nothing yet (the other `_phone.dart` files): it keeps no copy of the money on the phone; it offers email sign-in only; Gmail is connected in the web app; and it has no passkey, Face ID, camera or saving a file. It works with the real server.
- Bank SMS on the iPhone can come in as email (P22): the Shortcut in [technical-plan.md](technical-plan.md#the-iphone-shortcut-for-sms) sends each one to the person's own Gmail, and the Gmail reader keeps it as an SMS, on the server now and on the device later. Tried on Mahin's iPhone with a real bKash SMS. Still missing: the setup page doesn't explain the Shortcut, and nothing removes the old Shortcut that sends to `server/sms.ts`. While both run, each SMS arrives twice, and the TrxID joins the two into one entry. The server's SMS path goes away after Mahin's data has moved.
- Keeping everything on the device, with a locked backup file, and "Sync across devices" (P1 to P19). The web app already keeps a locked copy in the browser (`app/lib/kept/`), but only for opening without internet. The device can now keep the same tables and rebuild them the same way as the server (`app/lib/local/`). Built with `--dart-define=ON_DEVICE=true`, the app keeps everything there and reads Gmail itself (`device_calls.dart`); no build turns that on yet, and the server still reads everything. Still missing for it: the progress counts for going further back in Gmail, and the one-time move of Mahin's data. [live-system.md](live-system.md#moving-off-server-reading) has the plan.
- The phone apps keep the device tables in a locked SQLCipher database (`app/lib/kept/phone_copy_phone.dart`), with the same tables and columns as the server (D6); the web keeps them in the browser. Its key is made from the person's data key, so only a device with the data key can open the file, also from a backup; a new data key from another device locks the file again. Tested on the Mac and, with invented data, on Mahin's iPhone (`app/integration_test/`). Not tried on Android yet. Before step 4 (moving Mahin's data) it still needs: a phone build with `ON_DEVICE` and the real server tried on the iPhone; and the phone must not make a new data key when the Keychain can't be read yet, such as right after the phone restarts, because then the file is set aside as `sumbeam.db.unopened` and the phone starts empty. Each change writes every changed table again whole, which may get slow with many years of messages.
- Reading SMS by itself on Android.
- "Sync across devices" (G16, version 2 since 28 December) is built in `app/lib/sync/` and shows in Privacy and security only with `ON_DEVICE`. Each device sends its changes, locked with the data key, to `locked_changes`, and merges the other devices' changes into its own tables. The latest edit of each column wins, a removed row stays removed even when another device edited it meanwhile (Mahin's decision), and entries made from messages are made again on each device, with the same ids. It reads the others' changes when the app opens or comes back, and sends its own after each change. Adding a device is built too (`app/lib/sync/hand_over.dart`, `new_device_page.dart`, `add_device.dart`): the new device shows a QR code with a one-time public key, the old phone's camera opens Sumbeam, which asks first and sends the data key locked with that key, and a new device with no other device at hand opens the data with its passkey, passcode or recovery key. A device that isn't added yet can't replace the person's locked key on the server. Not tried yet with a real phone camera or a real passkey. Still missing: old changes are never folded together, so `locked_changes` only grows, and each sync compares every row, which may get slow with many years of messages.
- "A way back in" (P17, P18, version 2 since 28 December) is built in `app/lib/recovery/` and shows in Privacy and security only with `ON_DEVICE`. It makes the person's data key and locks it with a passkey, a passcode of at least 8 letters or digits, or a recovery key. A copy of the locked key goes to our server's `locked_keys` table, which the migration `20261228120000_sync_across_devices.sql` adds. Without internet, the copy stays on the device and is sent again later. Still missing: moving the data key out of the browser's storage on the web. The phone keeps it in the Keychain or Keystore. A real passkey hasn't been tried yet.
- The passkey choice is hidden where the device can't lock data with a passkey. As of December 2026: Android with Google Password Manager, Safari 18 or later with iCloud Keychain, Chrome and Edge 128 or later, Firefox 149 or later, and Windows Hello since the February 2026 update can. Chrome's own Mac profile passkeys can't, and some password managers make a passkey but give no secret; then the page says so and offers the other two ways. A browser that can't tell is given a try. The phone apps hide it until they are built, because a passkey there needs Android's Credential Manager and the iPhone's AuthenticationServices, plus files on sumbeam.app that tie the apps to the site.
- Notifications. The settings are there, but nothing is sent.
- Face ID and fingerprint.
- Signing in with Apple, and later with Facebook.
- Reading the amount and due date from a card's bill email. The person types them.

## Decided, not finished

- Asking whether two similar cards are one card or two.

## Known faults

- The list of banks and MFS in `app/lib/accounts/known_names.dart` was typed by hand. Banks merge and rename, so it needs a check each year.
- Mercantile Bank still has the plain icon. Its site's mark is too small to enlarge, and its apps use product brands. Dhaka Bank and LankaBangla Finance show only their word marks, small, because they have no separate mark. Standard Bank's own site now calls it Standard Islami Bank; the list still says Standard Bank.
- No bank has given permission for its logo yet. The letters in `docs/logo-permission.md` wait until other people use the app.

- An account saved with an empty sender (`senders` is `[""]`) claims every message whose last digits match no account, because every sender contains the empty text. When that account is removed, such new messages disappear without a question. Not fixed yet: the reader should ignore an empty sender, and the app should not save one.
- An account that was saved as a card by mistake stays one until the person changes it on the account's page. New ones are read right.
- Answering "Moved to Cash" doesn't raise the amount of cash. The weekly cash question finds the difference.
- A shop's name can still end in a city that isn't on the list in `reader/lib/src/names.dart`.
- A cash receipt is found only when it says "cash" in English and writes the currency beside the amount.
- A shop that sends a corrected receipt, for example after a tip, is asked about twice.

- Found in Mahin's review of 3 months of real entries (29 December), not fixed yet:
  - A university's payment receipt email, sent by its payment service, is read as money in. It should join the card payment of the same amount.
  - On a dual-currency card, the payment of the dollar part from the taka part is read as a card payment from no account. It is a move inside one card.
  - A bank's filler text "OTHER BANK" becomes the person's name on money in.
  - A transfer's note keeps the bank's whole line, such as "APP Trans, From A/C NO. … TO: …, due", where only the purpose ("due") helps.
  - A cash deposit in the person's own name is read as money in, not a move from Cash.
  - One shop shows under several names: an area cut short ("SAMPLE CAFE Gulsh"), a city joined to the name ("SAMPLE LTDDhaka"), or a store number. C31 says how to join them.
  - Ride receipts are read as spending from Cash, while the person pays by bKash or cash. Not checked against the message text yet.
  - A batch of old SMS sent on together became entries on "New account" with the arrival time as the date. Not checked against the message text yet; the empty-sender fault above may be the cause.
  - Card checks, declined retries that the bank reversed, and refunds made inside a shop's own app stay as spending, because no message says otherwise. Checking entries against statements would find them.

- The SMS setup page says "Add our shortcut", but there is no shared "Send to Sumbeam" shortcut to add. The button only copies the key, so the person has to build the shortcut by hand.
- A sender from the Shortcut arrives empty when the "sender" field is the message's Sender as it is: it reaches the server as a contact, not as text, and `server/sms.ts` keeps a sender only when it is text with letters. With no sender, the reader names the account "New account". On 28 December, Mahin's 87 old bKash SMS (79 entries) landed there. Mahin removed that account the same day, but its 74 open Inbox questions stayed, because removing an account didn't ask for a rebuild and the rebuild still asked about its entries. Now it does both: the open questions about a removed account go, answered ones stay, and Undo brings them back. Mahin's go at the first rebuild after this is online, except the 5 new_account questions, which only share the account's name and may be about other accounts. Not tried yet: putting the Sender through a Text action first. The setup page doesn't say any of this.
- The server answers `{"ok": true}` to the Shortcut even when the reader drops the message, on purpose, so a key tells nothing. The person can only see what arrived in Sumbeam itself.
- Sending old SMS again makes every entry twice, because `/add` keeps equal messages (two may be two real payments). A Shortcut can read old SMS with "Find Messages", but it can't continue where an earlier run stopped, so old SMS must be sent in one run (at most 300 a day per key).

## Not proven yet

- A real receipt paid in cash, read by the live app.
- A real Bangla message.
- The iPhone Shortcut's message automation with real bank SMS, a locked phone and no internet. Sending old SMS by hand with "Find Messages" worked on 28 December.
- Signing in with the real Google.
