# notifications

Owner: **Member B** (see docs/TEAM_GUIDE.md)

List with Today and earlier groups, Mark all read.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Notifications

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `notifications`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
