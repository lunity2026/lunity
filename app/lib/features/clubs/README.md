# clubs

Owner: **Member D** (see docs/TEAM_GUIDE.md)

Official clubs with membership, announcements and events with RSVP.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Club list
- [ ] Club details

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `clubs`
- `club_members`
- `club_events`
- `event_rsvps`
- `view clubs_overview`
- `posts (space_type = 'club')`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
