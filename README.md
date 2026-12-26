# Ward 55 Vote Counter

A small Flutter register for one neighbourhood, with Android and web clients and a shared Supabase database. One row represents one person. The count does not establish turnout or record how anyone voted.

## Start using the register

Tap **हिन्दी** or **English** above the sign-in form or register. Each device remembers its own choice. Names, addresses and identifiers stay as entered. Use a Hindi keyboard to enter Devanagari.

1. Choose **First time? Set up login** with an approved email and a private password. Copy the original confirmation link from the email and paste it on **Confirm email**, or enter a verification code if your email contains one. Never send that link or code to another person. If the link has already opened a localhost page, return to the app and try signing in. A successful email verification happens before the browser redirect.
2. If Supabase's default mailer cannot deliver a confirmation, the project owner can use **Authentication → Users → Add user → Create new user**. After verifying the address belongs to the member, enable **Auto Confirm User** and have that person set a private password. Keep email confirmation enabled for self-service signup. Supabase’s default email provider [limits who can receive messages](https://supabase.com/docs/guides/auth/auth-smtp).
3. Tap **Add voter**. Enter the name, father’s or husband’s name, house number, Gali number, colony and 10-digit mobile number. Choose **With voter ID** for Bhaag and voter numbers or **Without voter ID** for a 12-digit Aadhaar number. Use **Save & add at same house** to retain the address and Bhaag. A Bhaag and voter number pair must be unique across the register. Use a consistent format for leading zeros.
4. **Newest** groups entries by date added in India. **House**, **Gali**, and **Colony** show group totals. Houses with the same number on different streets or in different colonies count separately. Tap an entry to correct it or remove it after confirmation.
5. Tap **All colonies**, search for a colony and select it to group the list by Gali. Tap **All Galis** to search the streets in this colony and select one to group its entries by house. Use the × beside the selectors to return to the full register. The summary shows matching voters, houses and today’s additions. Adding a voter prefills the selected area. Search within the selected section. Pull down or tap refresh for changes from the other device. Opening the app again also refreshes it. After the first online load, Android saves changes locally and retries sync when the register opens, resumes or stays open for 30 seconds. Keep the web page loaded when offline. Wait for pending changes to clear before clearing storage or uninstalling.
6. **Excel** exports a ten-column .xlsx workbook in the selected order and language. If a filter or search is active, choose the matching voters or the full register. Aadhaar is masked in the list and workbook. Full numbers are stored in Supabase and the encrypted local cache. Collect them only with permission and proper authorization. Keep the downloaded file private. It contains personal data and is outside the app’s access controls.

## हिन्दी में उपयोग करें

- ऊपर **हिन्दी** दबाएँ। **सभी कॉलोनियाँ** में नाम खोजकर कॉलोनी चुनें। अब हर गली की अलग गिनती दिखेगी।
- **सभी गलियाँ** में गली नंबर चुनें। अब हर मकान के मतदाता एक साथ दिखेंगे। पूरी सूची पर लौटने के लिए × दबाएँ।
- **मतदाता जोड़ें** से नाम, पिता/पति का नाम, मकान, गली, कॉलोनी और मोबाइल नंबर भरें। वोटर आईडी है तो भाग और मतदाता नंबर भरें। नहीं है तो आधार नंबर भरें। **एक्सेल** से पूरी सूची या चुने हुए मतदाताओं की फ़ाइल सहेजें।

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

## Confirmation email settings

For the easiest phone setup, use **Authentication → Email Templates → Confirm signup** in Supabase. Paste [the bilingual code template](supabase/confirm-signup.html) into the message body and save. This replaces the link in future emails with a code for the app. The template file is not applied automatically. The app supports both options. If using link emails, set **Authentication → URL Configuration → Site URL** to the permanent HTTPS app URL accessible to both members. Keep the list of allowed redirects narrow. A private development preview is unsuitable for the second user.

## Supabase setup

The app defaults to the project's public URL and publishable client key. These values grant no anonymous access to the register. No server key is needed. To use a separate project, supply both `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` to flutter run or flutter build.

- On a new database, apply both SQL files under supabase/migrations in timestamp order. The second changes the initial private records into a shared list. Ensure there are no duplicate Bhaag and voter number pairs before using it on a populated database.
- In **Table Editor → register_members**, enter each approved email in lowercase. Membership and Supabase Auth accounts are separate. Only administrators should change this table. Removing membership revokes access on subsequent database requests. Downloaded copies cannot be revoked.
- Keep email verification on, anonymous sign-ins off and row-level security enabled. Configure the Auth site URL for confirmation redirects when deploying. For a fixed membership, turn off new signups after account setup.
- The SQL test under supabase/tests uses temporary fictional records and rolls back. Run it in the SQL editor on a test project with the migrations applied. The Dart tests use an in-memory store and do not need credentials.

Keep real names, email addresses, voter details, exports, passwords and private keys out of this public repository. Only collect records you are authorized to maintain.
