import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/firestore_profile_repository.dart';
import '../domain/profile.dart';
import '../domain/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => FirestoreProfileRepository(ref.watch(firestoreProvider)),
);

/// Signed-in user's own profile; null until set up.
final myProfileProvider = StreamProvider<Profile?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watch(user.uid);
});

/// Any user's public profile, cached per uid while in use.
final profileProvider = StreamProvider.autoDispose.family<Profile?, String>(
  (ref, uid) => ref.watch(profileRepositoryProvider).watch(uid),
);
