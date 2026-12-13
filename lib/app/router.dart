import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_state_provider.dart';

/// App routes. `/conversation/:id` is the deep-link target for notifications (Phase 8).
abstract final class Routes {
  static const splash = '/';
  static const signIn = '/sign-in';
  static const conversations = '/conversations';
  static String conversation(String id) => '/conversation/$id';
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authStateProvider);
  return GoRouter(
    initialLocation: Routes.splash,
    redirect: (context, state) {
      if (auth.isLoading) return Routes.splash;
      final signedIn = auth.value != null;
      final atAuth = state.matchedLocation == Routes.signIn;
      if (!signedIn) return atAuth ? null : Routes.signIn;
      if (atAuth || state.matchedLocation == Routes.splash) return Routes.conversations;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _Splash()),
      // Real screens replace these in P3.8 (auth) and Phase 4 (conversations).
      GoRoute(path: Routes.signIn, builder: (_, _) => const _Pending('Sign in')),
      GoRoute(path: Routes.conversations, builder: (_, _) => const _Pending('Conversations')),
      GoRoute(
        path: '/conversation/:id',
        builder: (_, state) => _Pending('Conversation ${state.pathParameters['id']}'),
      ),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Pending extends StatelessWidget {
  const _Pending(this.title);
  final String title;

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(title)), body: const SizedBox.shrink());
}
