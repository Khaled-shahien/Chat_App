import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/auth_providers.dart';
import '../features/notifications/presentation/push_providers.dart';
import '../features/presence/presentation/presence_providers.dart';
import '../features/safety/presentation/safety_providers.dart';
import 'router.dart';
import 'theme.dart';

/// Root widget: theme, router, and push wiring (register on sign-in, route taps).
class ChatApp extends ConsumerStatefulWidget {
  const ChatApp({super.key});

  @override
  ConsumerState<ChatApp> createState() => _ChatAppState();
}

class _ChatAppState extends ConsumerState<ChatApp> with WidgetsBindingObserver {
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final push = ref.read(pushServiceProvider);
    _taps = push.conversationTaps.listen(
      (id) => ref.read(routerProvider).push(Routes.conversation(id)),
    );
    unawaited(push.init());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Online only while the app is in front, like other messengers.
    unawaited(
      ref
          .read(presenceRepositoryProvider)
          .setActive(state == AppLifecycleState.resumed),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (prev, next) {
      final uid = next.value?.uid;
      if (uid != null && uid != prev?.value?.uid) {
        unawaited(ref.read(pushServiceProvider).register(uid));
        unawaited(ref.read(presenceRepositoryProvider).connect(uid));
      }
    });
    ref.watch(blockMirrorSyncProvider);
    return MaterialApp.router(
      title: 'Chat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
