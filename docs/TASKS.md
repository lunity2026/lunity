# Task list

Update 13 Dec: all screens are built (see README). The team now tests on phones, fixes bugs and polishes.

Tick items as they merge into `main`. P1 = must work for the demo, P2 = should work, P3 = nice to have.

## Member A - Lead, auth and backend
- [x] Database schema with RLS (`supabase/schema.sql`)
- [x] Splash, Onboarding, Login, Sign up, Role selection, Verification screens
- [x] Router with auth redirect
- [x] P1 Create the Supabase project and run the schema
- [x] P1 Create the private GitHub repo lunity2026/lunity
- [ ] P1 Run `push_to_github.bat`, then invite all members as collaborators
- [x] P1 Share the Supabase URL and anon key privately
- [ ] P1 Test the full sign-up -> code -> home flow on a real phone
- [x] P2 Demo data: create 6-8 test accounts and posts matching the designs (Arif, Nadia, Dr. Maya Sen...)
- [ ] P1 Review every pull request

## Member B - Design system, Home, Notifications, Settings
- [x] Theme (colors, fonts) and first shared widgets
- [x] Home screen, bottom navigation
- [x] P1 Check every shared widget against `designs/system/` (buttons, fields, chips, cards, avatar)
- [x] P1 Skeleton loader, empty state, error banner, confirm dialog, filter bottom sheet
- [x] P2 Notifications screen
- [x] P2 Settings screen (with Sign out)
- [ ] P3 Home tablet layout

## Member C - Help feed and Classrooms
- [x] Help feed with ask question and "helpful"
- [x] P1 Post details with replies and "Post reply"
- [x] P1 Feed filters (topic, status, sort)
- [x] P1 Classroom list (my classrooms, join with code)
- [x] P1 Classroom details (announcements, discussions, members)
- [x] P1 Create classroom bottom sheet (teachers only)

## Member D - People, Clubs and Communities
- [x] P1 Network (people you may know, follow, following, followers)
- [x] P1 User profile
- [x] P1 Edit profile with photo upload
- [x] P2 Directory
- [x] P2 Search
- [x] P2 Club list and Club details with events and RSVP
- [x] P2 Community list and Group details with join requests

## Member E - Messages, Admin and QA
- [x] P1 Messages inbox
- [x] P1 Chat with Supabase Realtime
- [x] P1 Message requests (accept, decline, block)
- [x] P2 Admin dashboard (role approvals, reports, audit log)
- [ ] P1 Testing checklist and bug Issues on GitHub (week 8)
- [ ] P1 Release APK on all five phones
- [ ] P1 Report, slides and demo video (everyone sends screenshots)
