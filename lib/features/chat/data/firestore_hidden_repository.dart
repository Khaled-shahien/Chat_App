import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/hidden.dart';

class FirestoreHiddenRepository implements HiddenRepository {
  FirestoreHiddenRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _hidden(String uid) =>
      _db.collection('users/$uid/hiddenMessages');

  @override
  Stream<Set<String>> watchIn(String uid, String conversationId) => _hidden(uid)
      .where('conversationId', isEqualTo: conversationId)
      .snapshots()
      .map(
        (s) => {
          for (final d in s.docs)
            if (d.data()['messageId'] case final String id) id,
        },
      );

  @override
  Stream<Set<String>> watchAll(String uid) =>
      _hidden(uid)
          .orderBy('hiddenAt', descending: true)
          .limit(500)
          .snapshots()
          .map((s) => {for (final d in s.docs) d.id});

  @override
  Stream<Map<String, DateTime>> watchCleared(String uid) => _db
      .collection('users/$uid/cleared')
      .snapshots()
      .map(
        (s) => {
          for (final d in s.docs)
            if ((d.data()['clearedAt'] as Timestamp?)?.toDate()
                case final DateTime t)
              d.id: t,
        },
      );

  @override
  Future<void> hide(String uid, String conversationId, String messageId) =>
      _hidden(uid).doc(HidePolicy.docId(conversationId, messageId)).set({
        'conversationId': conversationId,
        'messageId': messageId,
        'hiddenAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> clear(String uid, String conversationId) => _db
      .doc('users/$uid/cleared/$conversationId')
      .set({'clearedAt': FieldValue.serverTimestamp()});
}
