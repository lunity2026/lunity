# search

Owner: **Member D** (see docs/TEAM_GUIDE.md)

One search box, results grouped by Classrooms, People and Conversations.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Search

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `profiles`
- `posts`
- `classrooms`
- `communities`
- `clubs`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
