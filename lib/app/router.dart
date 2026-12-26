import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/app_mark.dart';
import '../core/widgets/try_again.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/auth/presentation/sign_out.dart';
import '../features/chat/presentation/chat_screen.dart';
import '../features/chat/presentation/starred_screen.dart';
import '../features/conversations/presentation/conversations_screen.dart';
import '../features/conversations/presentation/new_chat_screen.dart';
import '../features/groups/presentation/add_members_screen.dart';
import '../features/groups/presentation/create_group_screen.dart';
import '../features/groups/presentation/group_info_screen.dart';
import '../features/invites/presentation/invite_link_screen.dart';
import '../features/invites/presentation/join_group_screen.dart';
import '../features/presence/presentation/privacy_screen.dart';
import '../features/profile/domain/profile.dart';
import '../features/profile/presentation/contact_info_screen.dart';
import '../features/profile/presentation/profile_providers.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/profile_setup_screen.dart';
import '../features/safety/presentation/blocked_users_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../l10n/l10n.dart';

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
  String? pending,
}) {
  if (authLoading) return location == Routes.splash ? null : Routes.splash;
  if (!signedIn) return location == Routes.signIn ? null : Routes.signIn;
  if (profileLoading) return location == Routes.splash ? null : Routes.splash;
  if (!hasProfile) {
    return location == Routes.setupProfile ? null : Routes.setupProfile;
  }
  const entry = {Routes.splash, Routes.signIn, Routes.setupProfile};
  // A link opened before the app was ready (an invite) goes on once it is.
  return entry.contains(location) ? (pending ?? Routes.conversations) : null;
}

/// Maps provider state to [decideRedirect].
String? redirectFor({
  required AsyncValue<AuthUser?> auth,
  required AsyncValue<Profile?> profile,
  required String location,
  String? pending,
}) => decideRedirect(
  authLoading: auth.isLoading,
  signedIn: auth.value != null,
  // A profile that failed to load is not a missing one: the start screen offers to try again.
  profileLoading: !profile.hasValue,
  hasProfile: profile.value != null,
  location: location,
  pending: pending,
);

/// A chat opened from a notification, held until the app can show it (signed in, profile
/// loaded); otherwise a cold-start tap is replaced by the start-up redirect.
class PendingChatTap {
  String? _id;

  void offer(String conversationId) => _id = conversationId;

  /// The chat to open now, once [ready]; null while waiting or when there is none.
  String? take({required bool ready}) {
    if (!ready) return null;
    final id = _id;
    _id = null;
    return id;
  }
}

/// Holds an invite link opened while signed out or still starting, and hands it on once
/// [decide] would leave an entry screen.
class PendingLink {
  String? _pending;

  String? redirect(String location, String? Function(String? pending) decide) {
    final target = decide(_pending);
    if (location.startsWith('/join/')) {
      _pending = target == null ? null : location;
    } else if (target != null && target == _pending) {
      _pending = null;
    }
    return target;
  }
}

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

  final pending = PendingLink();
  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => pending.redirect(
      state.matchedLocation,
      (held) => redirectFor(
        auth: ref.read(authStateProvider),
        profile: ref.read(myProfileProvider),
        location: state.matchedLocation,
        pending: held,
      ),
    ),
    // A link the app does not know: the chat list, not a page in English about routes.
    onException: (_, _, router) => router.go(Routes.conversations),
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
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/join/:code',
        builder: (_, state) =>
            JoinGroupScreen(code: state.pathParameters['code']!),
      ),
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
            path: 'contact',
            builder: (_, state) =>
                ContactInfoScreen(conversationId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'invite',
            builder: (_, state) =>
                InviteLinkScreen(conversationId: state.pathParameters['id']!),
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

/// The start screen: a spinner while the account loads, and a way on when it does not.
class _Splash extends ConsumerStatefulWidget {
  const _Splash();

  @override
  ConsumerState<_Splash> createState() => _SplashState();
}

class _SplashState extends ConsumerState<_Splash> {
  static const _patience = Duration(seconds: 8);

  late final Timer _timer = Timer(
    _patience,
    () => setState(() => _slow = true),
  );
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _retry() {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid != null) ref.invalidate(profileOfUidProvider(uid));
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(myProfileProvider);
    final signedIn = ref.watch(authStateProvider).value != null;
    final error = profile.hasValue ? null : profile.error;
    return Scaffold(
      body: SafeArea(
        child: error == null && !(_slow && signedIn)
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppMark(size: 84),
                    SizedBox(height: 32),
                    CircularProgressIndicator(),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: TryAgain(
                      key: const Key('startRetry'),
                      message: error == null
                          ? context.l10n.slowStart
                          : context.l10n.failure(error),
                      onPressed: _retry,
                    ),
                  ),
                  TextButton(
                    onPressed: () => signOut(ref),
                    child: Text(context.l10n.signOut),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
      ),
    );
  }
}
