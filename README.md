# Money Tracker

A Flutter app for Android and iOS that shows where your money goes each month
and how much you can still spend while meeting a savings goal.

- **Month:** income, spending, what is left, spending by category, and the last six months.
- **Entries:** everything you added, by day. Tap to edit, swipe left to delete.
- **Budgets:** a monthly limit per category, with a warning from 80%.
- **Savings:** a monthly goal, a safe amount to spend per day, and tips from your own data.
- **Ribbon:** the month's income as a ribbon. Each coloured band is a category, and the grey threads are what is left.
- **Language:** Bangla or English, asked once and changed in Settings. In Bangla the app is called খরচের খাতা.
- **Theme:** a button at the top switches between white and black.
- **User manual:** opens for new people only, and for anyone from Settings.
- **Settings:** a daily reminder, your own categories, backup, restore and spreadsheet export.

Data is stored in SQLite on the phone, and the app works without internet or an
account. People who sign in with Google or an email also get their entries saved
online in Firebase and kept the same on all their phones. See [Accounts](#accounts).
Android cloud backup is turned off. Settings can save a backup file wherever
you choose, restore from one, and export all entries as CSV. On iPhone, the app's data is part of the
phone's normal iCloud or computer backup.

## Run it

Install [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or later, connect a phone, then:

```sh
flutter pub get
flutter run
```

Building for iPhone needs a Mac with Xcode. Open `ios/Runner.xcworkspace` once
and choose your Apple account under Signing & Capabilities.

## Web app

```sh
tool/build_web.sh
```

This fills `site`, which is committed. Vercel publishes that folder as it is
(`vercel.json`), because it can't build Flutter apps itself. Run the script and
commit `site` after changing the app. Keep the same web address: entries are tied to it.

Chrome and Edge run the WebAssembly build, which draws faster. Safari and Firefox run
the JavaScript build. Don't add cross-origin isolation headers: they can change where
the browser keeps the entries.

On an iPhone, open the address in Safari, tap Share, then Add to Home Screen, and
use the app from there. It works offline, and entries stay in that phone's browser
storage. There is no daily reminder in the web app.

`web/sqlite3.wasm` and `web/drift_worker.js` come from the `sqlite3` 3.9.4 and
`drift` 2.36.0 releases. Replace them when you upgrade those packages.

## Accounts

The app talks to Firebase Authentication and Cloud Firestore over their REST
APIs. `lib/cloud/config.dart` names the Firebase project. While it is empty, the
account section in Settings is hidden.

- Each category, entry, budget and goal is one document at
  `users/{userId}/records/{recordId}`. `firestore.rules` lets only its owner open it.
  Publish that file in the Firebase console after changing it.
- The phone's database stays the one the app uses. A sync takes over what other
  phones changed, then uploads what this one changed. The newest change wins.
- Signing out uploads what is left, then empties the app on that phone.

`test/firebase_test.dart` checks sign-in, syncing and the rules against a local
Firebase. It needs Java and the Firebase command line tool:

```sh
firebase emulators:exec --project demo-money --only auth,firestore \
  "FIREBASE_EMULATOR=127.0.0.1 flutter test test/firebase_test.dart"
```

## Work on it

```sh
flutter test
dart run build_runner build   # after changing tables in lib/data/database.dart
flutter build apk --release
```

Release builds are signed with the key named in `android/key.properties`. Keep
that key: Android only installs an update that is signed with the same one.

| Folder | What is in it |
|---|---|
| `lib/data` | Database tables and queries |
| `lib/logic` | Money, months, monthly totals and tips. No Flutter code |
| `lib/cloud` | Accounts and syncing |
| `lib/state` | Riverpod providers that join the two for the screens |
| `lib/screens`, `lib/widgets` | The interface |
| `lib/services` | The daily reminder, and saving and opening files |

Every text is written as `tr('English', 'বাংলা')` (`lib/logic/language.dart`), so add both
when you add one. Built-in categories are stored in English and translated when shown.

Amounts are stored as whole paisa, and dates as plain days such as `2026-12-25`.
When you change a table in a released app, raise `schemaVersion` and add a migration.

Made by Nazmus Sakib Sami.
