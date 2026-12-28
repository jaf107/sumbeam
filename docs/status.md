# Status

Last checked on 28 December 2026. Work in progress is in the [open pull requests](https://github.com/jaf107/sumbeam/pulls), not here.

**The web app is live at sumbeam.app, and one person uses it: Mahin.** It has the setup, Home, Activity, Accounts, Inbox, Months and Settings, on phones, tablets and computers. It reads Gmail and takes in SMS.

## Not built yet, but part of version 1

- The iPhone and Android apps. The code is shared, but neither has been built for or tried on a real phone.
- Keeping everything on the device, with a locked backup file, and "Sync across devices" (P1 to P19). The web app already keeps a locked copy in the browser (`app/lib/kept/`), but only for opening without internet. The device can now keep the same tables and rebuild them the same way as the server (`app/lib/local/`). Built with `--dart-define=ON_DEVICE=true`, the app keeps everything there and reads Gmail itself (`device_calls.dart`); no build turns that on yet, and the server still reads everything. Still missing for it: the iPhone Shortcut's SMS don't reach the device (P19), the progress counts for going further back in Gmail, a phone copy (the phone keeps nothing yet), sync, and the one-time move of Mahin's data. [live-system.md](live-system.md#moving-off-server-reading) has the plan.
- Reading SMS by itself on Android.
- Notifications. The settings are there, but nothing is sent.
- Face ID and fingerprint.
- Signing in with Apple, and later with Facebook.
- Reading the amount and due date from a card's bill email. The person types them.

## Decided, not finished

- Asking whether two similar cards are one card or two.

## Known faults

- The list of banks and MFS in `app/lib/accounts/known_names.dart` was typed by hand. Banks merge and rename, so it needs a check each year.
- These names on the list still have the plain icon. Their own pages had no sharp logo, only a word mark, or a mark too small to crop: Islami Bank Bangladesh, Bangladesh Krishi Bank, Commercial Bank of Ceylon, Dhaka Bank, Global Islami Bank, Habib Bank, Janata Bank, Mercantile Bank, NCC Bank, One Bank, Shahjalal Islami Bank, Shimanto Bank, Social Islami Bank, Standard Bank, State Bank of India, LankaBangla Finance, Rocket, Upay, tap. A press kit from each bank would fix it; ask in the permission letter.
- "Which card?" still offers any words, not the premium tiers of A24. The second card page waits for Mahin's yes on its drawing.
- No bank has given permission for its logo yet. The letters in `docs/logo-permission.md` are not sent.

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
