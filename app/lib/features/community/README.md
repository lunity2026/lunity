# community

Owner: **Member D** (see docs/TEAM_GUIDE.md)

Informal groups with owner, moderators and members. Private groups need a join request.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Community
- [ ] Group details

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `communities`
- `community_members`
- `posts (space_type = 'community')`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
