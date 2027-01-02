# The Sumbeam app

Built with Flutter 3.50. The screens work, with made-up data.

| To do this | Run |
| --- | --- |
| Start the app | `flutter run` |
| Test it | `flutter test` |
| Tidy the code | `dart format --page-width 120 .` |

Tests that need a server start `dev/small_supabase.ts` through `test/small_supabase.dart`. It takes a free port each time, so two test runs on one machine never meet. Don't give it a fixed port.

While `flutter run` is open, save a file and press `r`. The change shows in about a second.

## Where to start reading

1. `lib/main.dart` starts the app. Without a server address it uses a made-up server. The code is always 123456.
2. `lib/app.dart` holds the money, picks light or dark, and shows the lock, the setup or the tabs.
3. `lib/home/home_screen.dart` is the Home screen, from top to bottom.

| Folder | Holds |
| --- | --- |
| `lib/home/` | Home. `home_numbers.dart` works out the numbers and the other files draw them |
| `lib/activity/` | Activity. `activity_days.dart` searches the entries and groups them into days. `label_payments_page.dart` labels payments, such as a trip, found by `money/trips.dart`. `label_page.dart` shows one label |
| `lib/accounts/` | Accounts, cards and investments: their pages, and the questions behind each change. `edit_account.dart` renames and merges. `close_card.dart` closes a card and opens it again. `name_picker.dart` and `known_names.dart` offer the banks and MFS of Bangladesh |
| `lib/why/` | The message behind an account or entry. `reasons.dart` says what each marked word decided |
| `lib/coming_up/` | Bills, salary and other money still to come. `lib/money/coming_up.dart` works the list out |
| `lib/months/` | Looking back at other months: what changed and what was kept |
| `lib/halal/` | Interest kept apart until it is given away. The rules are in `lib/money/halal.dart` |
| `lib/card_fee/` | How far a card is towards paying no yearly fee. `lib/money/fee_year.dart` works it out |
| `lib/entries/` | Adding an entry, and changing, splitting or deleting one |
| `lib/inbox/` | The questions Sumbeam asks when it isn't sure, as a to-do list with filters. A tap opens `question_page.dart`. |
| `lib/setup/` | The first pages a new person sees. `setup_flow.dart` lists every step and what comes after it. What can wait is in `finish_setup_page.dart`, and `pick_categories_page.dart` gives many shops a category at once |
| `lib/lock/` | The optional passcode: choosing it, checking it, and the page that covers everything. `face_unlock*.dart` lets Face ID, Touch ID or a fingerprint open it too, next to the passcode |
| `lib/server/` | `server.dart` lists everything the app asks of our server. `real_server.dart` does it |
| `lib/loading/` | Turns the rows the server sends into what the screens show |
| `lib/saving/` | Finds what a tap changed and saves it. Start with `money_keeper.dart`, which also handles no internet |
| `lib/kept/` | The encrypted copy on this phone |
| `lib/recovery/` | "A way back in": the person's data key, locked with a passkey, a passcode or a recovery key on paper. Shown in Privacy and security only with `ON_DEVICE` |
| `lib/backup/` | The backup file: `backup_file.dart` locks and opens it with a password, and the pages save one or bring everything back. Shown only with `ON_DEVICE` |
| `lib/sync/` | "Sync across devices": `merge.dart` finds what changed and merges the other devices' changes, `locked_change.dart` locks each change, `hand_over.dart` and the two pages add a new device. Shown only with `ON_DEVICE` |
| `lib/local/` | The same tables as our database, kept on the device, and the same rebuild. `device_calls.dart` answers the app's calls from them when the app is built with `--dart-define=ON_DEVICE=true`; it is off otherwise. `columns.dart` is made from the migrations by `test/device_columns.test.ts` |
| `lib/settings/` | Settings and the pages behind it. `settings_screen.dart` lists the groups, and each group has its own page. `settings.dart` holds what the person chose |
| `lib/look/` | Colours, fonts, text sizes, icons and which bank has which logo (the pictures are in `logos/`). Screens never name a colour themselves |
| `lib/money/` | What an entry, an account and a bill are, and how amounts and days are written |
| `lib/shared/` | Parts that more than one screen uses |
| `lib/made_up/` | The invented person whose money you see, and a server that answers for them |

Four ideas explain most of the code:

- **A widget describes one part of the screen.** It has a `build` method that says what is inside it.
- **`setState` means "something changed, draw again".** On Home, only what the person chose to look at changes.
- **`MoneyStore` holds the money.** Screens read it, and every change goes through it. That is also why Undo works everywhere.
- **Numbers are worked out apart from the drawing.** That is why `test/home_numbers_test.dart` can check them without a screen.

## Nothing jumps

A tap may change what a part of the screen says, but not where the parts around it are. `test/nothing_moves_test.dart` checks this on seven screen sizes.

- When the words can change, `lib/shared/same_height.dart` keeps room for the longest of them.
- A list whose length depends on a choice stands at the end of its page.

## Tablets and computers

`lib/shared/room.dart` decides from the window's size whether the app is laid out for a phone, a tablet or a computer. Phones are the only ones with the bottom bar.

- `side_menu.dart` is the menu on the left. It has every part of the app.
- `split_page.dart` keeps a list on the left and opens what you choose on the right. `openPage` finds out by itself where a page goes.
- `small_window.dart` shows in the middle what a phone shows on the whole screen, such as adding an entry. On a computer the number keys are left out, because the keyboard has them.

The setup stays one page at a time on every device.

## The web app

`SERVER=https://<project>.supabase.co PUBLIC_KEY=sb_publishable_... sh tool/build_web.sh` builds it into `build/web`, ready to put online.

- `web/open_offline.js` keeps the app's own files in the browser, so Sumbeam opens without internet. It never keeps entries.
- `web/_headers` holds the rules the browser must follow, such as only talking to our own server. Cloudflare sends them along.

## The iPhone app

It needs Xcode, but no CocoaPods: Flutter fetches the few native plugins with Swift Package Manager. Each part that needs the phone itself has a `_phone.dart` file. Some of them do nothing yet, such as Gmail and the passkey.

Signing in with Google opens Apple's own sign-in window (`SignInWindow` in `ios/Runner/AppDelegate.swift`, called by `lib/server/outside_page_phone.dart`). Supabase's Google sign-in, the same one the web app uses, sends the person back to `app.sumbeam://signed-in`. The app needs no Google key of its own. Supabase must allow that address once: Authentication, URL Configuration, Redirect URLs, add `app.sumbeam://signed-in`. Without it, Google's page ends on sumbeam.app and the app stays signed out.

1. Put your Apple team ID in `ios/Flutter/Signing.xcconfig` as `DEVELOPMENT_TEAM = <team id>`. Git ignores that file. Don't choose the team in Xcode's Signing page, because Xcode then writes it into the project, which is public.
2. Plug in the iPhone and run `flutter run` to see the invented data. Add `--dart-define=SERVER=... --dart-define=PUBLIC_KEY=...` for the real server, and `--dart-define=GOOGLE_CLIENT=...` for Gmail with `ON_DEVICE` ([live-system.md](../docs/live-system.md#gmail-in-the-iphone-and-mac-apps)).
3. To test the phone's locked database on the iPhone with invented data, build `flutter build ios --release -t integration_test/phone_database_test.dart`. Install it with `xcrun devicectl device install app --device <id> build/ios/iphoneos/Runner.app`, and open it with `xcrun devicectl device process launch --device <id> app.sumbeam`. After about 20 seconds, fetch the result with `xcrun devicectl device copy from --device <id> --domain-type appDataContainer --domain-identifier app.sumbeam --source "Library/Application Support/phone-test-result.txt" --destination result.txt`. It says `passed`, or why it failed. `flutter test -d` doesn't work while the iPhone is connected without a cable. This test app replaces the installed Sumbeam, so put the real build back afterwards.

## The Mac app

It is the iPhone app on a Mac: the same `_phone.dart` files, the Keychain and the locked database. The window opens wide, with the menu on the left. `lib/setup/this_device_phone.dart` tells the setup that it is a computer. Signing in with Google uses the same Apple sign-in window as the iPhone (`SignInWindow` in `macos/Runner/MainFlutterWindow.swift`). The window can't get smaller than 400 by 600, the smallest one `test/every_device_test.dart` checks.

The app runs in Apple's App Sandbox. It may only reach the internet and its own Keychain group (`macos/Runner/*.entitlements`). The Keychain group needs a signed app, so even a test build needs your Apple team.

1. Put your Apple team ID in `macos/Flutter/Signing.xcconfig` as `DEVELOPMENT_TEAM = <team id>` and, on the next line, `CODE_SIGN_IDENTITY = Apple Development`. Git ignores that file.
2. The first time only, let Xcode make the Mac's signing profile: in `macos/`, run `xcodebuild -workspace Runner.xcworkspace -scheme Runner -allowProvisioningUpdates -derivedDataPath ../build/macos -quiet`.
3. `flutter run -d macos` opens it with the invented data. Add `--dart-define=SERVER=... --dart-define=PUBLIC_KEY=...` for the real server.
4. `flutter build macos --dart-define=SERVER=... --dart-define=PUBLIC_KEY=...` builds `build/macos/Build/Products/Release/Sumbeam.app`. Drag it into Applications.
5. `flutter test -d macos integration_test` tests the Keychain and the locked database on the Mac, with invented data. The test app has the same name as Sumbeam, but uses its own Keychain account and its own folder.

## The Android app

It is the iPhone app on Android: the same `_phone.dart` files. Each part that needs Android itself is a small Kotlin file in `android/app/src/main/kotlin/app/sumbeam/`.

- `SignInWindow.kt` opens Google's sign-in page in the phone's browser. The page comes back to `app.sumbeam://signed-in`, which `AndroidManifest.xml` sends to the open app.
- `SaveFile.kt` saves the entries file and the recovery key with Android's own save page.
- `FaceSet.kt` keeps a key that Android drops when a finger is added or removed, so fingerprint unlock turns off.
- The sign-in and the data key are in Android's locked store (`flutter_secure_storage`), and the device tables are in the locked SQLCipher database, as on the iPhone.

Gmail isn't made for Android yet: it needs its own Google client (`docs/status.md`).

You need the Android SDK and Java 21. `brew install --cask android-commandlinetools` and `brew install openjdk@21` give both. Set `JAVA_HOME=/opt/homebrew/opt/openjdk@21` before each build.

1. `flutter build apk --release --dart-define=SERVER=... --dart-define=PUBLIC_KEY=...` builds `build/app/outputs/flutter-apk/app-release.apk`. Leave out the two `--dart-define` for the invented data.
2. On the phone, open Settings, About phone, and tap Build number 7 times. Then turn on Developer options, USB debugging.
3. Plug in the phone and allow the Mac when the phone asks.
4. `adb install -r build/app/outputs/flutter-apk/app-release.apk` installs it. `flutter run --release` does the same and opens it.

The release build is signed with the debug key for now, so the Play Store won't take it. Install the next one over it the same way; the data stays.

To test on an emulator: `flutter emulators --launch <name>`, then `flutter test integration_test/android_test.dart integration_test/phone_database_test.dart`. `android_test.dart` says how to also test the sign-in return. An emulator needs about 8 GB of free disk.
