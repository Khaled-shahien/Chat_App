import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../presence/presentation/presence_providers.dart';
import '../data/firestore_safety_repository.dart';
import '../domain/safety_repository.dart';

final safetyRepositoryProvider = Provider<SafetyRepository>(
  (ref) => FirestoreSafetyRepository(ref.watch(firestoreProvider)),
);

/// Uids I have blocked, live.
final blockedUidsProvider = StreamProvider<Set<String>>(
  (ref) => ref
      .watch(safetyRepositoryProvider)
      .watchBlocked(ref.watch(currentUidProvider)),
);

/// Keeps the Realtime Database copy of my block list in step with Firestore while signed in.
/// Watched once by the app root; a failed sync is retried on the next change or sign-in.
final blockMirrorSyncProvider = Provider<void>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return;
  ref.listen(blockedUidsProvider, (_, next) {
    if (next case AsyncData(:final value)) {
      unawaited(
        ref
            .read(presenceRepositoryProvider)
            .syncBlocks(uid, value)
            .catchError((Object _) {}),
      );
    }
  }, fireImmediately: true);
});
