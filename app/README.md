# The Sumbeam app

Built with Flutter 3.50. Home, Activity and Accounts work, with made-up data. The other screens say "not built yet".

| To do this | Run |
| --- | --- |
| Start the app | `flutter run` |
| Look at every theme | `flutter run -t tool/preview.dart` |
| Test it | `flutter test` |
| Tidy the code | `dart format --page-width 120 .` |

While `flutter run` is open, save a file and press `r`. The change shows in about a second.

## Where to start reading

1. `lib/main.dart` starts the app and hands it the made-up data.
2. `lib/app.dart` holds the money, picks light or dark, and shows the tabs.
3. `lib/home/home_screen.dart` is the Home screen, from top to bottom.

| Folder | Holds |
| --- | --- |
| `lib/home/` | Home. `home_numbers.dart` works out the numbers and the other files draw them |
| `lib/activity/` | Activity. `activity_days.dart` searches the entries and groups them into days |
| `lib/accounts/` | Accounts, cards and investments: their pages, and the questions behind each change |
| `lib/look/` | Colours, fonts, text sizes and icons. Screens never name a colour themselves |
| `lib/money/` | What an entry, an account and a bill are, and how amounts and days are written |
| `lib/shared/` | Parts that more than one screen uses |
| `lib/made_up/` | The invented person whose money you see |

Four ideas explain most of the code:

- **A widget describes one part of the screen.** It has a `build` method that says what is inside it.
- **`setState` means "something changed, draw again".** On Home, only what the person chose to look at changes.
- **`MoneyStore` holds the money.** Screens read it, and every change goes through it. That is also why Undo works everywhere.
- **Numbers are worked out apart from the drawing.** That is why `test/home_numbers_test.dart` can check them without a screen.

The app icon is still Flutter's own, because Sumbeam has no logo yet.
