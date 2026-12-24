# JanGadna

A small Flutter register for one neighbourhood, with Android and web clients and a shared Supabase database. One row represents one listed voter. The count does not establish turnout or record how anyone voted.

## Start using the register

1. Use **First time? Set up login** with an approved email, choose a personal password, and open the email confirmation link. Return to JanGadna to sign in. Each member has a separate login and sees the same list.
2. If Supabase's default mailer cannot deliver a confirmation, the project owner can use **Authentication → Users → Add user → Create new user**. After verifying the address belongs to the member, enable **Auto Confirm User** and have that person set a private password. Keep email confirmation enabled for self-service signup. Supabase’s default email provider [limits who can receive messages](https://supabase.com/docs/guides/auth/auth-smtp).
3. Tap **Add voter**. Enter the name, father’s name, house number, Gali number, colony, Bhaag number and voter number. Use **Save & add at same house** to retain the address and Bhaag. A Bhaag and voter number pair must be unique across the register. Use a consistent format for leading zeros.
4. **Newest** groups entries by date added in India. **House**, **Gali**, and **Colony** show group totals. Houses with the same number on different streets or in different colonies count separately. Tap an entry to correct it or remove it after confirmation.
5. Search across all seven fields. Pull down or tap refresh for changes from the other device. Opening the app again also refreshes it. The register requires internet access.
6. **Excel** refreshes and saves all entries as a seven-column .xlsx workbook in the selected order, including rows hidden by search. Keep the downloaded file private. It contains personal data and is outside the app’s access controls.

## Run from source

Use Flutter 3.50.4 and Dart 3.14.4. For Android, install the Android SDK with platform 36 and Java 21. For the web, use a current browser.

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run -d chrome
flutter build web --release --no-web-resources-cdn
flutter build apk --release --split-per-abi
```

Serve the contents of build/web over HTTPS. For a modern Android phone use build/app/outputs/flutter-apk/app-arm64-v8a-release.apk. The Android test workflow builds a ZIP of APKs on pushes to main. The Flutter template uses a debug signing key for testing. Use a private, persistent signing key before distributing updates. Never commit signing credentials.

## Supabase setup

The app defaults to the project's public URL and publishable client key. These values grant no anonymous access to the register. No server key is needed. To use a separate project, supply both `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` to flutter run or flutter build.

- On a new database, apply both SQL files under supabase/migrations in timestamp order. The second changes the initial private records into a shared list. Ensure there are no duplicate Bhaag and voter number pairs before using it on a populated database.
- In **Table Editor → register_members**, enter each approved email in lowercase. Membership and Supabase Auth accounts are separate. Only administrators should change this table. Removing membership revokes access on subsequent database requests. Downloaded copies cannot be revoked.
- Keep email verification on, anonymous sign-ins off and row-level security enabled. Configure the Auth site URL for confirmation redirects when deploying. For a fixed membership, turn off new signups after account setup.
- The SQL test under supabase/tests uses temporary fictional records and rolls back. Run it in the SQL editor on a test project with the migrations applied. The Dart tests use an in-memory store and do not need credentials.

Keep real names, email addresses, voter details, exports, passwords and private keys out of this public repository. Only collect records you are authorized to maintain.
