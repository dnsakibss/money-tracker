<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banner-dark.png">
  <img src="docs/banner-light.png" alt="Money Tracker, called খরচের খাতা in Bangla. See where your money goes each month, and what you can still spend." width="100%">
</picture>

<h3 align="center"><a href="https://spendingmoney.vercel.app/">Open the app</a></h3>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.7-0d0d0d" alt="Version 1.7">
  <img src="https://img.shields.io/badge/runs_on-Android_and_web-0d0d0d" alt="Runs on Android and the web">
  <img src="https://img.shields.io/badge/built_with-Flutter-1f7fdb?logo=flutter&logoColor=white" alt="Built with Flutter">
  <img src="https://img.shields.io/badge/accounts-Firebase-e8451f?logo=firebase&logoColor=white" alt="Accounts with Firebase">
  <img src="https://img.shields.io/badge/language-বাংলা_and_English-12845a" alt="In Bangla and English">
</p>

Money Tracker is a spending diary in taka. Write down what you earn and spend, and it
shows where the month's money went, how much is left, and how much you can spend each
day and still reach your savings goal.

**বাংলায়:** খরচের খাতায় আয় ও খরচ লিখে রাখুন। মাসের টাকা কোথায় গেল, কত বাকি আছে, আর দিনে কত খরচ
করলে সঞ্চয়ের লক্ষ্যে পৌঁছাবেন, অ্যাপ তা দেখাবে।

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screens-dark.png">
  <img src="docs/screens-light.png" alt="Four screens of the app: the month, the entries by day, the budgets and the savings goal" width="100%">
</picture>

<sub>The pictures show sample data.</sub>

## The money ribbon

<img src="docs/demo.gif" alt="Scrolling the month, switching between white and black, and moving between the tabs" width="270" align="right">

The ribbon at the top of each month is your income. Every coloured band is a spending
category, and a wider band means more money went there. The grey threads are what you
have left, so they thin out as you spend.

**What it does**

- **Month:** income, spending, what is left, and the last six months side by side.
- **Entries:** everything you added, by day. Tap to edit, swipe left to delete.
- **Budgets:** a monthly limit for any category, with a warning from 80%.
- **Savings:** a goal, a safe amount to spend each day, and tips from your own entries.
- **Bangla or English:** the whole app, including dates and numbers.
- **White or black:** one button at the top.
- **Works offline:** no internet or account needed.
- **Accounts:** sign in with Google or email to see the same entries on every device.
- **Backup:** save everything to a file, bring it back, or export a spreadsheet.
- **Reminder:** a daily nudge on Android.

<br clear="right">

## Get it

| Device | How |
|---|---|
| Computer | Open [spendingmoney.vercel.app](https://spendingmoney.vercel.app/) |
| iPhone | Open the same address in Safari, tap Share, then Add to Home Screen |
| Android | Open the same address in Chrome, or [build the app](#run-it-yourself) |

## Your data

Entries are saved on your own device first. They go online only if you sign in, and then
only your account can open them. Android cloud backup is turned off. If you use an iPhone
build, its data is part of the phone's normal iCloud or computer backup.

## How it is built

```mermaid
flowchart LR
  A[Screens] <--> B[Riverpod providers]
  B <--> C[(SQLite on the device)]
  B --> D[Totals and tips]
  C <-->|only when signed in| E[Firebase]
```

Flutter draws the same app on Android and the web. The device's own database is always
the one in use, and Firebase only keeps devices the same.

## Run it yourself

Install [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or later, connect a phone, then:

```sh
flutter pub get
flutter run
```

Building for iPhone needs a Mac with Xcode. Open `ios/Runner.xcworkspace` once
and choose your Apple account under Signing & Capabilities.

<details>
<summary><b>Publishing the web app</b></summary>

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

</details>

<details>
<summary><b>Accounts and syncing</b></summary>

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

</details>

<details>
<summary><b>Tests, release builds and folders</b></summary>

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

</details>

---

<p align="center">Made by <b>Nazmus Sakib Sami</b></p>
