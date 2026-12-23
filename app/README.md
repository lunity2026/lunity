# LUnity (Flutter + Supabase)

> **Windows shortcut:** run `first_time_setup.bat` once, put your keys in `env.json`, then use `run_app.bat` and `build_apk.bat`. Full steps: `../docs/SETUP_WINDOWS.md`.

Verified campus community app for Leading University. Android + iOS from one Flutter codebase.
Design source: `Lunity_v1.zip` (31 screens, design system v1.0, Evergreen `#146C60`, Inter).

## 1. One-time setup

```bash
cd lunity
git init && git add . && git commit -m "scaffold"

# generate the android/ and ios/ folders (lib/ and pubspec.yaml stay as they are)
flutter create --platforms=android,ios --org edu.linden --project-name lunity .
git status          # if lib/main.dart shows as modified, run: git checkout lib/main.dart
rm -f test/widget_test.dart   # the generated sample test does not match this app

flutter pub get
dart run flutter_launcher_icons          # flat app icon -> Android + iOS
dart run flutter_native_splash:create    # native splash screen
```

## 2. Supabase

1. Create a project at supabase.com.
2. **SQL Editor** -> paste `supabase/schema.sql` -> Run.
   (Change `@linden.edu` inside `handle_new_user()` if your domain differs, and in `lib/core/env.dart`.)
3. **Authentication -> Providers -> Email**: enable, keep **Confirm email ON**, minimum password length 8.
4. **Authentication -> Email Templates -> Confirm signup**: the body must show the code, e.g.
   `Your LUnity code is {{ .Token }}` (the app uses the 6-digit code, not a link). OTP expiry: 600 s.
5. **Project Settings -> API**: copy the Project URL and the `anon` public key.
   Never put the `service_role` key in the app.

## 3. Run

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

Make the first admin (SQL Editor, runs as owner):

```sql
update public.profiles set role = 'admin' where email = 'you@linden.edu';
```

## 4. Release

* Android: set a signing key, then `flutter build appbundle` -> upload to Google Play Console.
* iOS: needs a Mac with Xcode + Apple Developer account. `flutter build ipa` -> App Store Connect.

## Project layout

```
lib/
  core/        env, theme (design tokens), router (go_router + auth redirect), shared widgets
  data/        models, repositories (all Supabase calls), Riverpod providers
  features/    splash, onboarding, auth (login/signup/role/verify), shell, home, help
supabase/schema.sql   tables + RLS + triggers + RPCs + views + storage
assets/icon/          flat app icon, adaptive foreground, splash logo
```

## Build status

| Done | Next (designed, placeholder screen exists) |
|---|---|
| Design system theme, app icon, splash | Network, Directory, User profile, Edit profile |
| Onboarding, Login (ID or email), Sign up, Role, Email-code verification | Community + Group details |
| Bottom nav / rail shell, auth-guarded routing | Classroom list + details (join code, announcements) |
| Home (live data), Help feed + ask question + "helpful" | Clubs + events/RSVP |
| Full DB schema with RLS | Messages, Chat (Realtime), Message requests |
| | Post details, Search, Notifications, Settings |
| | Admin dashboard (role approvals, reports, audit log) |

## Things to know

* The design's sign-up has no email field, but verification needs one, so Step 1 has an extra **University email** field.
* Teacher/staff sign-ups start as `student` until an admin approves them (`review_role_request`). Admins are created by SQL only.
* Login by University ID uses `email_for_university_id()`; add rate limiting (Edge Function) before public launch.
* Fonts load through `google_fonts` at runtime; for production, bundle Inter in `assets/` so it works offline.
* "Keep me signed in": Supabase already persists the session, so the checkbox from the design is not needed.
