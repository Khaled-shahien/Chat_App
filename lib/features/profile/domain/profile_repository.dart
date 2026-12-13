import 'profile.dart';

abstract interface class ProfileRepository {
  Stream<Profile?> watch(String uid);
  Future<Profile?> get(String uid);

  /// Claims [username] and writes the profile atomically. Throws
  /// `UsernameTakenFailure` when someone else owns the name.
  Future<void> create({
    required String uid,
    required String displayName,
    required String username,
  });

  /// Prefix search on username and display name. Excludes [excludeUid].
  Future<List<Profile>> search(String query, {required String excludeUid});
}
