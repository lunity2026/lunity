# Team guide

## Who owns what

Each member owns whole modules, from screen to Supabase query. Replace the letters with names.

| Member | Modules (folders in `app/lib/features/`) | Screens | Also |
| --- | --- | --- | --- |
| A - Saief (lead) | `auth`, `onboarding`, `splash` (done) | Splash, Onboarding, Sign up, Role, Verification, Login | Supabase, `schema.sql`, router, reviewing and merging pull requests |
| B | `home`, `notifications`, `settings`, `shell` | Home, Notifications, Settings, bottom nav | `lib/core/theme`, `lib/core/widgets` (shared widgets), loading, empty and error states |
| C | `help`, `classroom` | Help feed, Post details, Classroom list, Classroom details, Create classroom | Posts, replies and "helpful" queries |
| D | `network`, `search`, `clubs`, `community` | Network, Directory, User profile, Edit profile, Search, Club list, Club details, Community, Group details | Avatar upload, follow, events and RSVP |
| E | `messages`, `admin` | Messages, Message requests, Chat, Admin dashboard | Realtime chat, reports, testing checklist, APK builds, report and slides |

## Code rules

- Screens go in `lib/features/<module>/`. One file per screen, named `something_screen.dart`.
- All Supabase calls go in `lib/data/repositories.dart` and providers in `lib/data/providers.dart`. Screens never call Supabase directly.
- Use the colors and text styles from `lib/core/theme/` and the widgets in `lib/core/widgets/widgets.dart`. Don't hard-code colors.
- Need a new shared widget? Ask Member B, or add it to `widgets.dart` in its own pull request.
- Every list needs a loading state, an empty state and an error state.
- Run `flutter analyze` before you push. It must show no errors.

## Git workflow

1. Get the latest code: `git checkout main` then `git pull`.
2. Make a branch for your work: `git checkout -b feature/classroom-list`.
3. Commit small and often: `git commit -m "Classroom list: show my classrooms"`.
4. Push and open a pull request on GitHub: `git push -u origin feature/classroom-list`.
5. Member A reviews and merges it. Then delete the branch and start again from step 1.

Never push straight to `main`. Only touch another member's folder after talking to them.

## Meetings

A 15-minute check-in twice a week: what's done, what's next, what's blocking you. Track every screen as a GitHub Issue labelled P1, P2 or P3.

## Timeline

| Week | Dates | Goal |
| --- | --- | --- |
| 1 | 14-20 Dec | Everyone runs the app on their phone; theme and widgets finished |
| 2-3 | 21 Dec - 3 Jan | All screens built from the designs, dummy data allowed |
| 4-6 | 4-24 Jan | P1 features on real Supabase data: auth, help feed, classrooms, people, chat |
| 7 | 25-31 Jan | P2 features: clubs, communities, notifications, settings, admin |
| 8 | 1-7 Feb | Testing on real phones, bug fixing, polish |
| 9 | 8-13 Feb | Release APK, report, slides, demo video |
| - | 14 Feb | Final demo |

The full plan with the database and security rules is in `LUnity Flutter build plan.pdf`.
