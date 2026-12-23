# LUnity - team project folder

LUnity is a verified campus community app (help feed, classrooms, clubs, communities, messages) built in Flutter with a Supabase backend, for Android.

## What is in this folder

| Folder | What it holds |
| --- | --- |
| `app/` | The Flutter project. This is the code everyone works on and pushes to GitHub. |
| `app/supabase/schema.sql` | The whole database: tables, security rules (RLS), triggers, functions, storage. |
| `designs/screens/` | 28 screen designs (PDF), one per screen. |
| `designs/system/` | Design system, components and feedback states (colors, fonts, buttons, dialogs). |
| `docs/` | Build plan, team guide, task list and Windows setup steps. |

## Links

- GitHub (private): https://github.com/lunity2026/lunity
- Supabase project: `lunity` (Seoul) in the LUnity organization, account lunity2026@gmail.com, URL `https://fldiajmnjqfrgdwsghgp.supabase.co`

## Start here

1. Read `docs/SETUP_WINDOWS.md` and get the app running on your phone.
2. Read `docs/TEAM_GUIDE.md` to see which modules you own and how we use Git.
3. Pick your tasks from `docs/TASKS.md`.

## Current status (13 Dec 2026)

All 9 modules are built on real Supabase data:

- Auth (sign up, login, roles), Home, Help feed + post discussions with live replies
- Classrooms (join code, create, announcements, pin, discussions, members), Clubs (events + RSVP, posts, members), Communities (join/request, create, moderate)
- Network, Directory, Profiles (follow, edit, photo upload), Search (people, posts, spaces, recent searches)
- Messages: live chat with typing indicator, online status, read receipts, photo and file sharing, message requests, block and report
- Notifications (live in-app alerts, unread badges), Settings (dark mode, preferences, export data), Admin dashboard (role approvals, reports, announcements, audit log)
- Offline mode: lists you opened before still show when the network is down
- Demo content: 11 demo people and 3 items in every section; every new account gets 3 chats, 2 message requests and memberships

Not done yet: phone push notifications while the app is closed (needs Firebase, see docs/SETUP_WINDOWS.md section 6).
