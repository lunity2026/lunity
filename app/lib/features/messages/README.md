# messages

Owner: **Member E** (see docs/TEAM_GUIDE.md)

Use Supabase Realtime on messages for the chat. Messages from people you don't follow arrive as requests (status = pending).

## Screens to build

Designs are in `designs/screens/` at the project root.

- [ ] Messages
- [ ] Message requests
- [ ] Chat
- [ ] Block dialog (Feedback and overlays)

## Supabase tables and functions

Defined in `supabase/schema.sql`. Add the queries to `lib/data/repositories.dart` and providers to `lib/data/providers.dart`, never call Supabase from a screen.

- `conversations`
- `conversation_members`
- `messages`
- `blocks`
- `function start_direct_conversation(other, first_message)`

## When a screen is ready

Replace its `ComingSoonScreen` route in `lib/core/router/app_router.dart`, then open a pull request.
