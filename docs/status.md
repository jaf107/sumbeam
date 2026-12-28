# Status

Last checked on 28 December 2026. Work in progress is in the [open pull requests](https://github.com/jaf107/sumbeam/pulls), not here.

**The web app is live at sumbeam.app, and one person uses it: Mahin.** It has the setup, Home, Activity, Accounts, Inbox, Months and Settings, on phones, tablets and computers. It reads Gmail and takes in SMS.

## Not built yet, but part of version 1

- The iPhone and Android apps. The code is shared, but neither has been built for or tried on a real phone.
- Keeping everything on the device, with a locked backup file, and "Sync across devices" (P1 to P19). The web app already keeps a locked copy in the browser (`app/lib/kept/`), but only for opening without internet. The device can now keep the same tables and rebuild them the same way as the server (`app/lib/local/`). Built with `--dart-define=ON_DEVICE=true`, the app keeps everything there and reads Gmail itself (`device_calls.dart`); no build turns that on yet, and the server still reads everything. Still missing for it: the iPhone Shortcut's SMS don't reach the device (P19), the progress counts for going further back in Gmail, a phone copy (the phone keeps nothing yet), and the one-time move of Mahin's data. [live-system.md](live-system.md#moving-off-server-reading) has the plan.
- Reading SMS by itself on Android.
- "Sync across devices" (G16) is built in `app/lib/sync/` and shows in Privacy and security only with `ON_DEVICE`. Each device sends its changes, locked with the data key, to `locked_changes`, and merges the other devices' changes into its own tables. The latest edit of each column wins, a removed row stays removed even when another device edited it meanwhile (Claude's suggestion, not yet confirmed by Mahin), and entries made from messages are made again on each device, with the same ids. It reads the others' changes when the app opens or comes back, and sends its own after each change. Adding a device is built too (`app/lib/sync/hand_over.dart`, `new_device_page.dart`, `add_device.dart`): the new device shows a QR code with a one-time public key, the old phone's camera opens Sumbeam, which asks first and sends the data key locked with that key, and a new device with no other device at hand opens the data with its passkey, passcode or recovery key. A device that isn't added yet can't replace the person's locked key on the server. Not tried yet with a real phone camera or a real passkey. Still missing: old changes are never folded together, so `locked_changes` only grows, and each sync compares every row, which may get slow with many years of messages.
- "A way back in" (P17, P18) is built in `app/lib/recovery/` and shows in Privacy and security only with `ON_DEVICE`. It makes the person's data key and locks it with a passkey, a passcode of at least 8 letters or digits, or a recovery key. A copy of the locked key goes to our server's `locked_keys` table, which the migration `20261228120000_sync_across_devices.sql` adds. Without internet, the copy stays on the device and is sent again later. Still missing: moving the data key from the browser's storage into the phone's own safe place. A real passkey hasn't been tried yet.
- The passkey choice is hidden where the device can't lock data with a passkey. As of December 2026: Android with Google Password Manager, Safari 18 or later with iCloud Keychain, Chrome and Edge 128 or later, Firefox 149 or later, and Windows Hello since the February 2026 update can. Chrome's own Mac profile passkeys can't, and some password managers make a passkey but give no secret; then the page says so and offers the other two ways. A browser that can't tell is given a try. The phone apps hide it until they are built, because a passkey there needs Android's Credential Manager and the iPhone's AuthenticationServices, plus files on sumbeam.app that tie the apps to the site.
- Notifications. The settings are there, but nothing is sent.
- Face ID and fingerprint.
- Signing in with Apple, and later with Facebook.
- Reading the amount and due date from a card's bill email. The person types them.

## Decided, not finished

- Asking whether two similar cards are one card or two.
- The Inbox's "Were you on a trip?" (C30) remembers "No" in a new settings column, `not_trips`. Its migration (`20261228120000_not_trips.sql`) waits for Mahin's yes before it runs on the live project. Until it runs there, the app version with the question must not go out. The device's own tables (`app/lib/local/columns.dart`) don't have the column yet.

## Known faults

- The list of banks and MFS in `app/lib/accounts/known_names.dart` was typed by hand. Banks merge and rename, so it needs a check each year.
- Mercantile Bank still has the plain icon. Its site's mark is too small to enlarge, and its apps use product brands. Dhaka Bank and LankaBangla Finance show only their word marks, small, because they have no separate mark. Standard Bank's own site now calls it Standard Islami Bank; the list still says Standard Bank.
- No bank has given permission for its logo yet. The letters in `docs/logo-permission.md` wait until other people use the app.

- The server test "nothing new appears on an account that was removed" fails on some machines and at some times of day, also on `main`. It seems to depend on the clock.
- An account that was saved as a card by mistake stays one until the person changes it on the account's page. New ones are read right.
- Answering "Moved to Cash" doesn't raise the amount of cash. The weekly cash question finds the difference.
- A shop's name can still end in a city that isn't on the list in `reader/lib/src/names.dart`.
- A cash receipt is found only when it says "cash" in English and writes the currency beside the amount.
- A shop that sends a corrected receipt, for example after a tip, is asked about twice.

## Not proven yet

- A real receipt paid in cash, read by the live app.
- A real Bangla message.
- The iPhone Shortcut with real bank SMS, a locked phone and no internet.
- Signing in with the real Google.
