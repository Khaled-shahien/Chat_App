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
/// The signed-in user's profile: loading until their own profile document answers.
///
/// Keyed by uid on purpose. A single stream provider that emitted null while signed out kept
/// that null as its "previous value" when the user arrived, so a slow start looked like a
/// user without a profile and flashed profile setup. Per-uid state starts empty instead.
final myProfileProvider = Provider<AsyncValue<Profile?>>((ref) {
  final auth = ref.watch(authStateProvider);
  final uid = auth.value?.uid;
  if (uid == null) {
    return auth.isLoading ? const AsyncLoading() : const AsyncData(null);
  }
  return ref.watch(profileOfUidProvider(uid));
});

/// My profile by uid; a try-again button reloads it.
final profileOfUidProvider = StreamProvider.family<Profile?, String>(
  (ref, uid) => ref.watch(profileRepositoryProvider).watch(uid),
);

/// Any user's public profile, cached per uid while in use.
final profileProvider = StreamProvider.autoDispose.family<Profile?, String>(
  (ref, uid) => ref.watch(profileRepositoryProvider).watch(uid),
);

/// Shown for someone whose profile is gone (a deleted account).
const deletedAccountName = 'Deleted account';

/// A person's shown name: '…' while loading, [deletedAccountName] once known to be missing.
final displayNameProvider = Provider.autoDispose.family<String, String>(
  (ref, uid) => switch (ref.watch(profileProvider(uid))) {
    AsyncData(:final value) => value?.displayName ?? deletedAccountName,
    _ => '…',
  },
);
