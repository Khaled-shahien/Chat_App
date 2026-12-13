import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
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
