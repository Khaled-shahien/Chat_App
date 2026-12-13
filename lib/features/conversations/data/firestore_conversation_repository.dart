import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/failure.dart';
import '../domain/conversation.dart';
import '../domain/conversation_repository.dart';

class FirestoreConversationRepository implements ConversationRepository {
  FirestoreConversationRepository(this._db, {Random? random})
      : _random = random ?? Random.secure();

  final FirebaseFirestore _db;
  final Random _random;

  static DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

  static Conversation _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const {};
    final last = data['lastMessage'] as Map<String, dynamic>?;
    return Conversation(
      id: d.id,
      type: data['type'] == 'group' ? ConversationType.group : ConversationType.direct,
      memberIds: List<String>.from(data['memberIds'] as List? ?? const []),
      typingKey: data['typingKey'] as String? ?? '',
      name: data['name'] as String?,
      photoUrl: data['photoUrl'] as String?,
      ownerId: data['ownerId'] as String?,
      lastActivityAt: _time(data['lastActivityAt']),
      lastMessage: last == null
          ? null
          : LastMessage(
              id: last['id'] as String? ?? '',
              senderId: last['senderId'] as String? ?? '',
              type: last['type'] as String? ?? 'text',
              preview: last['preview'] as String? ?? '',
              createdAt: _time(last['createdAt']),
            ),
    );
  }

  static MemberState _memberFromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const {};
    return MemberState(
      conversationId: d.reference.parent.parent!.id,
      uid: data['uid'] as String? ?? d.id,
      role: data['role'] as String? ?? 'member',
      lastReadAt: _time(data['lastReadAt']),
      pinned: data['pinned'] as bool? ?? false,
      archived: data['archived'] as bool? ?? false,
      markedUnread: data['markedUnread'] as bool? ?? false,
      mutedUntil: _time(data['mutedUntil']),
    );
  }

  @override
  Stream<List<Conversation>> watchMine(String uid, {int limit = 50}) => _db
      .collection('conversations')
      .where('memberIds', arrayContains: uid)
      .orderBy('lastActivityAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(_fromDoc).toList());

  @override
  Stream<Conversation?> watch(String conversationId) => _db
      .doc('conversations/$conversationId')
      .snapshots()
      .map((d) => d.exists ? _fromDoc(d) : null);

  @override
  Stream<Map<String, MemberState>> watchMyStates(String uid) => _db
      .collectionGroup('members')
      .where('uid', isEqualTo: uid)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.reference.parent.parent!.id: _memberFromDoc(d)});

  @override
  Stream<List<MemberState>> watchMembers(String conversationId) => _db
      .collection('conversations/$conversationId/members')
      .snapshots()
      .map((s) => s.docs.map(_memberFromDoc).toList());

  @override
  Future<int> countUnread(String conversationId, {required String me, DateTime? since}) async {
    Query<Map<String, dynamic>> q = _db.collection('conversations/$conversationId/messages');
    if (since != null) q = q.where('createdAt', isGreaterThan: Timestamp.fromDate(since));
    final snap = await q.count().get();
    return snap.count ?? 0;
  }

  String _typingKey() =>
      base64Url.encode(List<int>.generate(24, (_) => _random.nextInt(256))).replaceAll('=', '');

  @override
  Future<String> openDirect({required String me, required String other}) async {
    final id = Conversation.directId(me, other);
    final ref = _db.doc('conversations/$id');
    try {
      final existing = await ref.get();
      if (existing.exists) return id;
    } on FirebaseException catch (e) {
      // Reading a conversation that does not exist yet is denied by the rules.
      if (e.code != 'permission-denied') throw AppFailure.from(e);
    }
    final pair = [me, other]..sort();
    final batch = _db.batch()
      ..set(ref, {
        'type': 'direct',
        'directKey': '${pair[0]}_${pair[1]}',
        'memberIds': pair,
        'createdBy': me,
        'createdAt': FieldValue.serverTimestamp(),
        'lastActivityAt': FieldValue.serverTimestamp(),
        'typingKey': _typingKey(),
      });
    for (final m in pair) {
      batch.set(ref.collection('members').doc(m), {
        'uid': m,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
        'addedBy': me,
      });
    }
    try {
      await batch.commit();
    } catch (e) {
      throw AppFailure.from(e);
    }
    return id;
  }

  @override
  Future<void> updateMyState(String conversationId, String uid, Map<String, Object?> changes) =>
      _db.doc('conversations/$conversationId/members/$uid').update(changes);

  @override
  Future<void> markRead(String conversationId, String uid, {String? lastMessageId}) =>
      _db.doc('conversations/$conversationId/members/$uid').update({
        'lastReadAt': FieldValue.serverTimestamp(),
        'markedUnread': false,
        'lastReadMessageId': ?lastMessageId,
      });
}
