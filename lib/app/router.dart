import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/chat/presentation/chat_screen.dart';
import '../features/chat/presentation/starred_screen.dart';
import '../features/conversations/presentation/conversations_screen.dart';
import '../features/conversations/presentation/new_chat_screen.dart';
import '../features/groups/presentation/add_members_screen.dart';
import '../features/groups/presentation/create_group_screen.dart';
import '../features/groups/presentation/group_info_screen.dart';
import '../features/presence/presentation/privacy_screen.dart';
import '../features/profile/domain/profile.dart';
import '../features/profile/presentation/profile_providers.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/profile_setup_screen.dart';
import '../features/safety/presentation/blocked_users_screen.dart';

/// App routes. `/conversation/:id` is also the notification deep-link target.
abstract final class Routes {
  static const splash = '/';
  static const signIn = '/sign-in';
  static const setupProfile = '/setup-profile';
  static const conversations = '/conversations';
  static const newChat = '/new-chat';
  static const newGroup = '/new-group';
  static String conversation(String id) => '/conversation/$id';
}

/// Pure redirect decision, unit-tested without Firebase.
String? decideRedirect({
  required bool authLoading,
  required bool signedIn,
  required bool profileLoading,
  required bool hasProfile,
  required String location,
}) {
  if (authLoading) return location == Routes.splash ? null : Routes.splash;
  if (!signedIn) return location == Routes.signIn ? null : Routes.signIn;
  if (profileLoading) return location == Routes.splash ? null : Routes.splash;
  if (!hasProfile) {
    return location == Routes.setupProfile ? null : Routes.setupProfile;
  }
  const entry = {Routes.splash, Routes.signIn, Routes.setupProfile};
  return entry.contains(location) ? Routes.conversations : null;
}

/// Maps provider state to [decideRedirect].
String? redirectFor({
  required AsyncValue<AuthUser?> auth,
  required AsyncValue<Profile?> profile,
  required String location,
}) => decideRedirect(
  authLoading: auth.isLoading,
  signedIn: auth.value != null,
  profileLoading: profile.isLoading && !profile.hasValue,
  hasProfile: profile.value != null,
  location: location,
);

/// Bridges Riverpod auth/profile state into go_router refreshes without rebuilding it.
class _RouterRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref
    ..listen(authStateProvider, (_, _) => refresh.ping())
    ..listen(myProfileProvider, (_, _) => refresh.ping())
    ..onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      return redirectFor(
        auth: ref.read(authStateProvider),
        profile: ref.read(myProfileProvider),
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _Splash()),
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(
        path: Routes.setupProfile,
        builder: (_, _) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: Routes.conversations,
        builder: (_, _) => const ConversationsScreen(),
      ),
      GoRoute(path: Routes.newChat, builder: (_, _) => const NewChatScreen()),
      GoRoute(
        path: Routes.newGroup,
        builder: (_, _) => const CreateGroupScreen(),
      ),
      GoRoute(path: '/privacy', builder: (_, _) => const PrivacyScreen()),
      GoRoute(path: '/starred', builder: (_, _) => const StarredScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/privacy/blocked',
        builder: (_, _) => const BlockedUsersScreen(),
      ),
      GoRoute(
        path: '/conversation/:id',
        builder: (_, state) => ChatScreen(
          conversationId: state.pathParameters['id']!,
          focusMessageId: state.uri.queryParameters['focus'],
        ),
        routes: [
          GoRoute(
            path: 'info',
            builder: (_, state) =>
                GroupInfoScreen(conversationId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'add-members',
            builder: (_, state) =>
                AddMembersScreen(conversationId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
