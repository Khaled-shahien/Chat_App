import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/message.dart';
import '../domain/message_repository.dart';

class FirestoreMessageRepository implements MessageRepository {
  FirestoreMessageRepository(this._db);

  final FirebaseFirestore _db;

  static Message fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const {};
    final reply = data['replyTo'] as Map<String, dynamic>?;
    return Message(
      id: d.id,
      senderId: data['senderId'] as String? ?? '',
      type: MessageType.values.asNameMap()[data['type']] ?? MessageType.text,
      text: data['text'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      editedAt: (data['editedAt'] as Timestamp?)?.toDate(),
      deletedForEveryone: data['deletedForEveryone'] as bool? ?? false,
      forwarded: data['forwarded'] as bool? ?? false,
      pending: d.metadata.hasPendingWrites,
      replyTo: reply == null
          ? null
          : ReplyRef(
              messageId: reply['messageId'] as String? ?? '',
              senderId: reply['senderId'] as String? ?? '',
              preview: reply['preview'] as String? ?? '',
            ),
    );
  }

  @override
  Stream<List<Message>> watchLatest(String conversationId, {required int limit}) => _db
      .collection('conversations/$conversationId/messages')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map(fromDoc).toList());

  @override
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
  }) {
    final conv = _db.doc('conversations/$conversationId');
    final batch = _db.batch()
      ..set(conv.collection('messages').doc(messageId), {
        'senderId': senderId,
        'type': 'text',
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
        'clientCreatedAt': Timestamp.now(),
        if (replyTo != null)
          'replyTo': {
            'messageId': replyTo.messageId,
            'senderId': replyTo.senderId,
            'preview': replyTo.preview,
          },
      })
      ..update(conv, {
        'lastActivityAt': FieldValue.serverTimestamp(),
        'lastMessage': {
          'id': messageId,
          'senderId': senderId,
          'type': 'text',
          'preview': MessagePolicy.preview(text),
          'createdAt': FieldValue.serverTimestamp(),
        },
      })
      ..update(conv.collection('members').doc(senderId), {
        'lastReadAt': FieldValue.serverTimestamp(),
        'lastReadMessageId': messageId,
      });
    return batch.commit();
  }
}
