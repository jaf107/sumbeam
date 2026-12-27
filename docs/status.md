# Status

Last checked on 27 December 2026. Work in progress is in the [open pull requests](https://github.com/jaf107/sumbeam/pulls), not here.

**The web app is live at sumbeam.app, and one person uses it: Mahin.** It has the setup, Home, Activity, Accounts, Inbox, Months and Settings, on phones, tablets and computers. It reads Gmail and takes in SMS.

## Not built yet, but part of version 1

- The iPhone and Android apps. The code is shared, but neither has been built for or tried on a real phone.
- Phone-only: keeping everything on the phone, with a locked backup file.
- Reading SMS by itself on Android.
- Notifications. The settings are there, but nothing is sent.
- Face ID and fingerprint. The web app has a passcode.
- Signing in with Apple, and later with Facebook.
- Reading the amount and due date from a card's bill email. The person types them.

## Decided, not finished

- Clearer Inbox questions: a to-do list with icons, the account as a badge, related payments, kinds of money in, and own labels.
- "Why it's here": showing which words of a message made an account or entry.
- Asking whether two similar cards are one card or two.

## Known faults

- A purchase on a card with a separate dollar limit gets no taka cost, so it isn't counted.
- A bank account can be taken for a card when the card's email about a bill payment arrives first.
- A rise on a card that the person calls "money in" counts as income, which breaks the money rules.
- One email that arrives late can raise three wrong questions, because balances are compared in the order of arrival.
- Shop names keep the city, country or phone number that the card network adds.

## Not proven yet

- A real Bangla message.
- The iPhone Shortcut with real bank SMS, a locked phone and no internet.
- Signing in with the real Google.
