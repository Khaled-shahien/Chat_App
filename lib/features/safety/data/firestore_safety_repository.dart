import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/failure.dart';
import '../domain/safety.dart';
import '../domain/safety_repository.dart';

class FirestoreSafetyRepository implements SafetyRepository {
  FirestoreSafetyRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _blocks =>
      _db.collection('blocks');

  @override
  Stream<Set<String>> watchBlocked(String me) => _blocks
      // The rules only allow reading blocks I made, so the query must say so.
      .where('blocker', isEqualTo: me)
      .snapshots()
      .map(
        (s) => {
          for (final d in s.docs)
            if (d.data()['blocked'] case final String uid) uid,
        },
      )
      .handleError((Object e) => throw AppFailure.from(e));

  @override
  Future<void> block(String me, String other) async {
    try {
      await _blocks.doc(BlockPolicy.blockId(me, other)).set({
        'blocker': me,
        'blocked': other,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> unblock(String me, String other) async {
    try {
      await _blocks.doc(BlockPolicy.blockId(me, other)).delete();
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  @override
  Future<void> report(Report r) async {
    final note = ReportPolicy.normalizeNote(r.note);
    try {
      await _db.collection('reports').add({
        'reporterId': r.reporterId,
        'targetUid': r.targetUid,
        'reason': r.reason.wire,
        'conversationId': ?r.conversationId,
        'messageId': ?r.messageId,
        'note': ?note,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw AppFailure.from(e);
    }
  }
}
