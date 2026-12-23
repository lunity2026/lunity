import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/admin/admin_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/role_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/auth/verify_screen.dart';
import '../../features/classroom/classroom_details_screen.dart';
import '../../features/classroom/classroom_list_screen.dart';
import '../../features/clubs/club_details_screen.dart';
import '../../features/clubs/club_list_screen.dart';
import '../../features/community/community_screen.dart';
import '../../features/community/group_details_screen.dart';
import '../../features/help/help_feed_screen.dart';
import '../../features/help/post_details_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/messages/chat_screen.dart';
import '../../features/messages/message_requests_screen.dart';
import '../../features/messages/messages_screen.dart';
import '../../features/network/directory_screen.dart';
import '../../features/network/edit_profile_screen.dart';
import '../../features/network/network_screen.dart';
import '../../features/network/user_profile_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/blocked_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shell/main_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/home/campus_update_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

const _publicRoutes = {'/splash', '/onboarding', '/login', '/signup', '/signup/details', '/role', '/verify'};

/// Sign-in screens were designed in light mode only; keep them light.
Widget _light(Widget child) => Theme(data: AppTheme.light(), child: child);

final routerProvider = Provider<GoRouter>((ref) {
  final auth = Supabase.instance.client.auth;
  final refresh = _AuthRefresh(auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = auth.currentSession != null;
      final loc = state.matchedLocation;
      if (!loggedIn && !_publicRoutes.contains(loc)) return '/onboarding';
      if (loggedIn && _publicRoutes.contains(loc) && loc != '/splash') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => PageTone(teal: true, child: const SplashScreen())),
      GoRoute(path: '/onboarding', builder: (_, __) => _light(const OnboardingScreen())),
      GoRoute(path: '/login', builder: (_, __) => _light(const LoginScreen())),
      // Sign-up: step 1 role, step 2 details, step 3 code.
      GoRoute(path: '/signup', builder: (_, __) => _light(const RoleScreen())),
      GoRoute(path: '/signup/details', builder: (_, __) => _light(const SignupScreen())),
      GoRoute(path: '/role', redirect: (_, __) => '/signup'),
      GoRoute(path: '/verify', builder: (_, __) => _light(const VerifyScreen())),

      // Five bottom-nav tabs (each keeps its own scroll position).
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/network', builder: (_, __) => const NetworkScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/community', builder: (_, __) => const CommunityScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/classrooms', builder: (_, __) => const ClassroomListScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/messages', builder: (_, __) => const MessagesScreen())]),
        ],
      ),

      // Pushed on top of the tabs.
      GoRoute(path: '/help', builder: (_, __) => PageTone(child: const HelpFeedScreen())),
      GoRoute(path: '/post/:id', builder: (_, s) => PageTone(child: PostDetailsScreen(postId: s.pathParameters['id']!))),
      // Club and community posts: same layout, separate from Help.
      GoRoute(
          path: '/space-post/:id',
          builder: (_, s) => PageTone(child: PostDetailsScreen(postId: s.pathParameters['id']!, spacePost: true))),
      GoRoute(path: '/classroom/:id', builder: (_, s) => PageTone(child: ClassroomDetailsScreen(classroomId: s.pathParameters['id']!))),
      GoRoute(
          path: '/group/:id',
          builder: (_, s) => PageTone(
              child: GroupDetailsScreen(
                  communityId: s.pathParameters['id']!, initialTab: s.uri.queryParameters['tab'] == 'members' ? 1 : 0))),
      GoRoute(path: '/clubs', builder: (_, __) => PageTone(child: const ClubListScreen())),
      GoRoute(
          path: '/club/:id',
          builder: (_, s) => PageTone(
              child: ClubDetailsScreen(clubId: s.pathParameters['id']!, initialTab: s.uri.queryParameters['tab'] == 'members' ? 2 : 0))),
      GoRoute(path: '/profile/:id', builder: (_, s) => PageTone(child: UserProfileScreen(userId: s.pathParameters['id']!))),
      GoRoute(path: '/edit-profile', builder: (_, __) => PageTone(child: const EditProfileScreen())),
      GoRoute(path: '/complete-profile', builder: (_, __) => PageTone(child: const EditProfileScreen(setup: true))),
      GoRoute(path: '/directory', builder: (_, __) => PageTone(child: const DirectoryScreen())),
      GoRoute(path: '/search', builder: (_, __) => PageTone(child: const SearchScreen())),
      GoRoute(path: '/chat/:id', builder: (_, s) => PageTone(child: ChatScreen(conversationId: s.pathParameters['id']!))),
      GoRoute(path: '/requests', builder: (_, __) => PageTone(child: const MessageRequestsScreen())),
      GoRoute(path: '/notifications', builder: (_, __) => PageTone(child: const NotificationsScreen())),
      GoRoute(path: '/update/:id', builder: (_, s) => PageTone(child: CampusUpdateScreen(updateId: s.pathParameters['id']!))),
      GoRoute(path: '/settings', builder: (_, __) => PageTone(child: const SettingsScreen())),
      GoRoute(path: '/blocked', builder: (_, __) => PageTone(child: const BlockedScreen())),
      GoRoute(path: '/admin', builder: (_, __) => PageTone(child: const AdminScreen())),
    ],
  );
});
