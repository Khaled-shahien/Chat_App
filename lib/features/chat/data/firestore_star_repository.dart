import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firestore_fields.dart';
import '../domain/starred.dart';

class FirestoreStarRepository implements StarRepository {
  FirestoreStarRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users/$uid/starred');

  @override
  Stream<List<StarredRef>> watchAll(String uid) =>
      _col(uid)
          .orderBy('starredAt', descending: true)
          .limit(StarPolicy.listLimit)
          .snapshots()
          .map(
            (s) => [
              for (final d in s.docs)
                StarredRef(
                  conversationId: textOf(d.data()['conversationId']) ?? '',
                  messageId: textOf(d.data()['messageId']) ?? '',
                  starredAt: timeOf(d.data()['starredAt']),
                ),
            ],
          );

  @override
  Stream<Set<String>> watchIn(String uid, String conversationId) => _col(uid)
      .where('conversationId', isEqualTo: conversationId)
      .snapshots()
      .map(
        (s) => {
          for (final d in s.docs)
            if (d.data()['messageId'] case final String id) id,
        },
      );

  @override
  Future<void> star(String uid, String conversationId, String messageId) =>
      _col(uid).doc(StarPolicy.docId(conversationId, messageId)).set({
        'conversationId': conversationId,
        'messageId': messageId,
        'starredAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> unstar(String uid, String conversationId, String messageId) =>
      _col(uid).doc(StarPolicy.docId(conversationId, messageId)).delete();
}
