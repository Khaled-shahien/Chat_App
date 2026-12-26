import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firestore_fields.dart';
import '../domain/read_receipts.dart';

class FirestoreReadReceiptsRepository implements ReadReceiptsRepository {
  FirestoreReadReceiptsRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<bool> watchEnabled(String uid) => _db
      .doc('users/$uid')
      .snapshots()
      .map((s) => mapOf(s.data()?['settings'])?['readReceipts'] != false);

  @override
  Future<void> setEnabled(String uid, bool enabled) async {
    final ref = _db.doc('users/$uid');
    try {
      await ref.update({'settings.readReceipts': enabled});
    } on FirebaseException catch (e) {
      if (e.code != 'not-found') rethrow;
      await ref.set({
        'createdAt': FieldValue.serverTimestamp(),
        'settings': {'readReceipts': enabled},
      });
    }
  }

  @override
  Stream<Map<String, DateTime>> watchPrivateReads(String uid) => _db
      .collection('users/$uid/reads')
      .snapshots()
      .map(
        (s) => {
          for (final d in s.docs)
            if (d.data()['readAt'] case final Timestamp t) d.id: t.toDate(),
        },
      );

  @override
  Future<void> markReadPrivately(String conversationId, String uid) =>
      (_db.batch()
            ..set(_db.doc('users/$uid/reads/$conversationId'), {
              'readAt': FieldValue.serverTimestamp(),
            })
            ..update(_db.doc('conversations/$conversationId/members/$uid'), {
              'markedUnread': false,
              'lastDeliveredAt': FieldValue.serverTimestamp(),
            }))
          .commit();
}
