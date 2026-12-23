# network

Owner: **Member D** (see docs/TEAM_GUIDE.md)

Follow people, browse the directory, view and edit profiles. Department, batch and email cannot be edited.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Network
- [ ] Directory
- [ ] User profile
- [ ] Edit profile

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `profiles`
- `follows`
- `storage bucket avatars`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
