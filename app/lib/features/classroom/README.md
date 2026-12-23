# classroom

Owner: **Member C** (see docs/TEAM_GUIDE.md)

Teachers create classrooms and post announcements; students join with the join code. No assignments, grading or attendance.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Classroom list
- [ ] Classroom details
- [ ] Create classroom (bottom sheet in Feedback and overlays)

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `classrooms`
- `classroom_join_codes`
- `classroom_members`
- `classroom_posts`
- `view classrooms_overview`
- `function join_classroom(code)`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
