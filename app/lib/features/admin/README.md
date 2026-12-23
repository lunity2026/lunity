# admin

Owner: **Member E** (see docs/TEAM_GUIDE.md)

Only role = admin. Every admin action must write to audit_log.

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Admin dashboard
- [ ] Admin dashboard - Desktop (stretch goal)

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `role_requests`
- `reports`
- `audit_log`
- `campus_updates`
- `function review_role_request(request, approve)`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
