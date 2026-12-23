# Setup on Windows

Every member does steps 1-4 once. Only the lead (Member A) does step 5.

## 1. Install the tools

1. Flutter SDK (stable). Unzip it to a short path such as `C:\src\flutter`, then add `C:\src\flutter\bin` to the Windows PATH.
2. Android Studio, with the Android SDK, Android SDK Command-line Tools and one emulator. Or use your own phone with Developer options and USB debugging on.
3. Git for Windows.
4. VS Code with the Flutter extension (or use Android Studio).

Open a new terminal and run:

```
flutter doctor
flutter doctor --android-licenses
```

Fix everything marked with a red X before going on.

## 2. Get the code

The repo is private: https://github.com/lunity2026/lunity

- **Lead (once):** double-click `push_to_github.bat` in the project folder, then invite each member in GitHub > Settings > Collaborators.
- **Everyone else:** accept the invite email, then:

```
git clone https://github.com/lunity2026/lunity.git
cd lunity\app
```

## 3. First-time setup

Double-click `first_time_setup.bat` inside `app/`. It:

- creates the `android/` and `ios/` folders (your `lib/` code is kept),
- generates the app icon and splash screen,
- creates `env.json` from `env.example.json`.

## 4. Add the Supabase keys and run

1. Open `env.json` and paste the Project URL and anon key. Ask Member A for them.
   Project URL: `https://fldiajmnjqfrgdwsghgp.supabase.co`. The anon key is in Supabase > Project Settings > API Keys > Legacy API keys > `anon` `public` > Copy.
2. Connect your phone or start the emulator.
3. Double-click `run_app.bat`.

`env.json` is in `.gitignore`, so the keys never go to GitHub. Never put the `service_role` key anywhere in the app.

## 5. Supabase project (already done on 13 Dec 2026)

Project `lunity` (Seoul, ap-northeast-2) in the LUnity organization, Supabase account lunity2026@gmail.com. The schema is loaded: 25 tables, all with RLS. These are the steps if you ever need to rebuild it:

1. Create a project at supabase.com with the team account.
2. SQL Editor: paste all of `supabase/schema.sql` and click Run. Then paste `supabase/schema_v2_upgrade.sql` and click Run (chat media, notifications, demo data).
   Change `linden.edu` in `handle_new_user()` and in `lib/core/env.dart` if you use a different email domain.
3. Authentication > Sign In / Providers: **Confirm email is OFF for testing**, so sign-up logs in straight away and no email is needed.
4. For the final version: set up custom SMTP (Authentication > Emails > SMTP Settings, e.g. a free Resend or Brevo account), put `Your LUnity code is {{ .Token }}` in the Confirm sign up template, then turn Confirm email back ON. The app then asks for the 6-digit code automatically.
   To allow only university emails, run: `update public.app_config set value = 'your-uni.edu' where key = 'allowed_email_domain';` and set `UNIVERSITY_EMAIL_DOMAIN` in `env.json`.
5. Project Settings > API: copy the Project URL and anon key and share them privately with the team.
6. Make yourself admin after you sign up, in the SQL Editor:

```sql
update public.profiles set role = 'admin' where email = 'you@linden.edu';
```

## Building the APK

Double-click `build_apk.bat`. The APK opens in Explorer at `build\app\outputs\flutter-apk\app-release.apk`; send it to the team to install.

## 6. Optional: phone push notifications (app closed)

The app already shows live alerts and badges while it is open. To also get alerts when it is closed:

1. Create a Firebase project, add an Android app with package `edu.linden.lunity`, and download `google-services.json` into `app/android/app/`.
2. Add the `firebase_core` and `firebase_messaging` packages and save each device token in Supabase.
3. Add a Supabase Edge Function that sends a push through Firebase when a row is added to `notifications`.

## 7. Make yourself admin (to see the Admin dashboard)

In the Supabase SQL Editor:

```sql
update public.profiles set role = 'admin' where email = 'YOUR-EMAIL';
```
