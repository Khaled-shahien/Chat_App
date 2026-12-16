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
      type: data['type'] == 'group'
          ? ConversationType.group
          : ConversationType.direct,
      memberIds: List<String>.from(data['memberIds'] as List? ?? const []),
      typingKey: data['typingKey'] as String? ?? '',
      name: data['name'] as String?,
      description: data['description'] as String?,
      permissions: GroupPermissions.fromMap(
        data['permissions'] as Map<String, dynamic>?,
      ),
      photoUrl: data['photoUrl'] as String?,
      photoPath: data['photoPath'] as String?,
      inviteCode: data['inviteCode'] as String?,
      ownerId: data['ownerId'] as String?,
      lastActivityAt: _time(data['lastActivityAt']),
      pinnedMessageIds: [
        for (final id in data['pinnedMessageIds'] as List? ?? const [])
          if (id is String) id,
      ],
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
      lastDeliveredAt: _time(data['lastDeliveredAt']),
      joinedAt: _time(data['joinedAt']),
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
      .map(
        (s) => {
          for (final d in s.docs)
            d.reference.parent.parent!.id: _memberFromDoc(d),
        },
      );

  @override
  Stream<List<MemberState>> watchMembers(String conversationId) => _db
      .collection('conversations/$conversationId/members')
      .snapshots()
      .map((s) => s.docs.map(_memberFromDoc).toList());

  @override
  Future<int> countUnread(
    String conversationId, {
    required String me,
    DateTime? since,
  }) async {
    Query<Map<String, dynamic>> q = _db.collection(
      'conversations/$conversationId/messages',
    );
    if (since != null) {
      q = q.where('createdAt', isGreaterThan: Timestamp.fromDate(since));
    }
    final snap = await q.count().get();
    return snap.count ?? 0;
  }

  String _typingKey() => base64Url
      .encode(List<int>.generate(24, (_) => _random.nextInt(256)))
      .replaceAll('=', '');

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

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  DocumentReference<Map<String, dynamic>> _conv(String id) =>
      _db.doc('conversations/$id');

  Map<String, Object> _change(String action, String uid, String me) => {
    'action': action,
    'uid': uid,
    'by': me,
    'at': FieldValue.serverTimestamp(),
  };

  @override
  Future<({String id, List<String> failed})> createGroup({
    required String me,
    required String name,
    String? description,
    GroupPermissions permissions = const GroupPermissions(),
    List<String> memberIds = const [],
  }) async {
    final ref = _db
        .collection('conversations')
        .doc('g_${_typingKey().substring(0, 20)}');
    final desc = description?.trim() ?? '';
    final batch = _db.batch()
      ..set(ref, {
        'type': 'group',
        'name': name.trim(),
        if (desc.isNotEmpty) 'description': desc,
        'ownerId': me,
        'permissions': permissions.toMap(),
        'memberIds': [me],
        'createdBy': me,
        'createdAt': FieldValue.serverTimestamp(),
        'lastActivityAt': FieldValue.serverTimestamp(),
        'typingKey': _typingKey(),
      })
      ..set(ref.collection('members').doc(me), {
        'uid': me,
        'role': 'owner',
        'joinedAt': FieldValue.serverTimestamp(),
        'addedBy': me,
      });
    await _guard(batch.commit);
    final failed = <String>[];
    for (final uid in memberIds.where((u) => u != me).toSet()) {
      try {
        await addMember(ref.id, me: me, uid: uid);
      } on AppFailure {
        failed.add(uid);
      }
    }
    return (id: ref.id, failed: failed);
  }

  /// A group event line, written in the same batch as the change it records (the rules check
  /// they match). It does not touch the list preview.
  void _eventLine(
    WriteBatch batch,
    DocumentReference<Map<String, dynamic>> conv,
    String me,
    Map<String, Object> event,
  ) {
    batch.set(conv.collection('messages').doc(), {
      'senderId': me,
      'type': 'system',
      'event': event,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> addMember(
    String conversationId, {
    required String me,
    required String uid,
  }) {
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref, {
        // arrayUnion appends, which the rules check as memberIds.concat([uid]).
        'memberIds': FieldValue.arrayUnion([uid]),
        'lastMembershipChange': _change('add', uid, me),
      })
      ..set(ref.collection('members').doc(uid), {
        'uid': uid,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
        'addedBy': me,
      });
    _eventLine(batch, ref, me, {'action': 'add', 'target': uid});
    return _guard(batch.commit);
  }

  @override
  Future<void> removeMember(
    String conversationId, {
    required String me,
    required String uid,
  }) {
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref, {
        'memberIds': FieldValue.arrayRemove([uid]),
        'lastMembershipChange': _change('remove', uid, me),
      })
      ..delete(ref.collection('members').doc(uid));
    _eventLine(batch, ref, me, {'action': 'remove', 'target': uid});
    return _guard(batch.commit);
  }

  @override
  Future<void> setRole(
    String conversationId, {
    required String me,
    required String uid,
    required GroupRole role,
  }) {
    assert(role == GroupRole.admin || role == GroupRole.member);
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref.collection('members').doc(uid), {'role': role.name});
    _eventLine(batch, ref, me, {
      'action': role == GroupRole.admin ? 'promote' : 'demote',
      'target': uid,
    });
    return _guard(batch.commit);
  }

  @override
  Future<void> transferOwnership(
    String conversationId, {
    required String me,
    required String to,
  }) {
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref, {'ownerId': to})
      ..update(ref.collection('members').doc(to), {'role': 'owner'})
      ..update(ref.collection('members').doc(me), {'role': 'admin'});
    _eventLine(batch, ref, me, {'action': 'owner', 'target': to});
    return _guard(batch.commit);
  }

  @override
  Future<void> updateGroupInfo(
    String conversationId, {
    required String me,
    required String name,
    String? description,
    String? previousName,
  }) {
    final desc = description?.trim() ?? '';
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref, {
        'name': name.trim(),
        'description': desc.isEmpty ? FieldValue.delete() : desc,
      });
    // The rules allow a rename line only when the name really changed.
    if (previousName != null && previousName != name.trim()) {
      _eventLine(batch, ref, me, {'action': 'rename', 'name': name.trim()});
    }
    return _guard(batch.commit);
  }

  @override
  Future<void> setInviteCode(
    String conversationId, {
    required String me,
    String? code,
    String? previous,
  }) {
    final ref = _conv(conversationId);
    final batch = _db.batch();
    if (previous != null) batch.delete(_db.doc('invites/$previous'));
    if (code != null) {
      batch.set(_db.doc('invites/$code'), {
        'cid': conversationId,
        'createdBy': me,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    batch.update(ref, {'inviteCode': code ?? FieldValue.delete()});
    return _guard(batch.commit);
  }

  @override
  Future<void> joinWithInvite(
    String conversationId, {
    required String me,
    required String code,
  }) {
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref, {
        'memberIds': FieldValue.arrayUnion([me]),
        'lastMembershipChange': {..._change('join', me, me), 'code': code},
      })
      ..set(ref.collection('members').doc(me), {
        'uid': me,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
        'addedBy': me,
      });
    _eventLine(batch, ref, me, {'action': 'join'});
    return _guard(batch.commit);
  }

  @override
  Future<void> setGroupPhoto(
    String conversationId, {
    required String me,
    String? path,
  }) {
    final ref = _conv(conversationId);
    final batch = _db.batch()
      ..update(ref, {'photoPath': path ?? FieldValue.delete()});
    _eventLine(batch, ref, me, {
      'action': path == null ? 'photo_removed' : 'photo',
    });
    return _guard(batch.commit);
  }

  @override
  Future<void> updatePermissions(
    String conversationId,
    GroupPermissions permissions,
  ) => _guard(
    () => _conv(conversationId).update({'permissions': permissions.toMap()}),
  );

  @override
  Future<void> updateMyState(
    String conversationId,
    String uid,
    Map<String, Object?> changes,
  ) => _db.doc('conversations/$conversationId/members/$uid').update(changes);

  @override
  Future<void> setPinned(String conversationId, List<String> messageIds) => _db
      .doc('conversations/$conversationId')
      .update({'pinnedMessageIds': messageIds});

  @override
  Future<void> markDelivered(String conversationId, String uid) => _db
      .doc('conversations/$conversationId/members/$uid')
      .update({'lastDeliveredAt': FieldValue.serverTimestamp()});

  @override
  Future<void> markRead(
    String conversationId,
    String uid, {
    String? lastMessageId,
  }) => _db.doc('conversations/$conversationId/members/$uid').update({
    'lastReadAt': FieldValue.serverTimestamp(),
    'markedUnread': false,
    'lastReadMessageId': ?lastMessageId,
  });
}
