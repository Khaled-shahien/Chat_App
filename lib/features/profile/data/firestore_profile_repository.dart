import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/failure.dart';
import '../../../core/doc_fields.dart';
import '../domain/profile.dart';
import '../domain/profile_repository.dart';

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db);

  final FirebaseFirestore _db;

  static Profile? _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    return data == null ? null : fromData(d.id, data);
  }

  static Profile fromData(String uid, Map<String, dynamic> data) => Profile(
    uid: uid,
    displayName: textOf(data['displayName']) ?? '',
    username: textOf(data['username']) ?? '',
    photoPath: textOf(data['photoPath']),
    bio: textOf(data['bio']),
  );

  @override
  Stream<Profile?> watch(String uid) => _db
      .doc('profiles/$uid')
      // Metadata changes too: they tell when "not on this phone" becomes "not on the server".
      .snapshots(includeMetadataChanges: true)
      .where(
        (d) => isAnswer(exists: d.exists, fromCache: d.metadata.isFromCache),
      )
      .map(_fromDoc);

  /// Without a connection Firestore answers "no such document" for a profile it never
  /// downloaded. Taken as an answer, it sent people with an account to profile setup and called
  /// their friends deleted accounts. Only the server knows that a profile is missing.
  static bool isAnswer({required bool exists, required bool fromCache}) =>
      exists || !fromCache;

  @override
  Future<Profile?> get(String uid) async =>
      _fromDoc(await _db.doc('profiles/$uid').get());

  @override
  Future<void> create({
    required String uid,
    required String displayName,
    required String username,
  }) async {
    final name = UsernamePolicy.normalize(username);
    final claim = _db.doc('usernames/$name');
    try {
      final existing = await claim.get();
      if (existing.exists && existing.data()?['uid'] != uid) {
        throw const UsernameTakenFailure();
      }
      final batch = _db.batch();
      if (!existing.exists) batch.set(claim, {'uid': uid});
      batch.set(_db.doc('profiles/$uid'), {
        'displayName': displayName.trim(),
        'username': name,
        'usernameLower': name,
        'searchName': displayName.trim().toLowerCase(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } on FirebaseException catch (e) {
      // A concurrent claim of the same name surfaces as permission-denied.
      if (e.code == 'permission-denied') throw const UsernameTakenFailure();
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> updateDetails(
    String uid, {
    required String displayName,
    required String bio,
  }) async {
    final name = displayName.trim();
    final about = bio.trim();
    try {
      await _db.doc('profiles/$uid').update({
        'displayName': name,
        'searchName': name.toLowerCase(),
        'bio': about.isEmpty ? FieldValue.delete() : about,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> setPhoto(String uid, {String? path}) async {
    try {
      await _db.doc('profiles/$uid').update({
        'photoPath': path ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<List<Profile>> search(
    String query, {
    required String excludeUid,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];
    final end = '$q\uf8ff';
    final results = await Future.wait([
      _db
          .collection('profiles')
          .where('usernameLower', isGreaterThanOrEqualTo: q)
          .where('usernameLower', isLessThan: end)
          .limit(20)
          .get(),
      _db
          .collection('profiles')
          .where('searchName', isGreaterThanOrEqualTo: q)
          .where('searchName', isLessThan: end)
          .limit(20)
          .get(),
    ]);
    final byUid = <String, Profile>{};
    for (final snap in results) {
      for (final d in snap.docs) {
        final p = _fromDoc(d);
        if (p != null && p.uid != excludeUid) byUid[p.uid] = p;
      }
    }
    return byUid.values.toList()
      ..sort((a, b) => a.username.compareTo(b.username));
  }
}
