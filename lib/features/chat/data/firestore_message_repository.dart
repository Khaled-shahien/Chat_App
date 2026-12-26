import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firestore_fields.dart';
import '../domain/message.dart';
import '../domain/message_repository.dart';
import '../domain/search.dart';

class FirestoreMessageRepository implements MessageRepository {
  FirestoreMessageRepository(this._db);

  final FirebaseFirestore _db;

  static Message fromDoc(DocumentSnapshot<Map<String, dynamic>> d) => fromData(
    d.id,
    d.data() ?? const {},
    pending: d.metadata.hasPendingWrites,
  );

  static Message fromData(
    String id,
    Map<String, dynamic> data, {
    bool pending = false,
  }) {
    final reply = mapOf(data['replyTo']);
    return Message(
      id: id,
      senderId: textOf(data['senderId']) ?? '',
      type: MessageType.values.asNameMap()[data['type']] ?? MessageType.text,
      text: textOf(data['text']),
      createdAt: timeOf(data['createdAt']),
      editedAt: timeOf(data['editedAt']),
      deletedForEveryone: flagOf(data['deletedForEveryone']),
      forwarded: flagOf(data['forwarded']),
      pending: pending,
      attachments: [
        for (final a in listOf(data['attachments']))
          if (a is Map) Attachment.fromMap(a),
      ],
      location: SharedLocation.fromMap(data['location']),
      event: SystemEvent.fromMap(data['event']),
      mentions: listOf(data['mentions']).whereType<String>().toList(),
      reactions: {
        for (final e in (mapOf(data['reactions']) ?? const {}).entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      },
      replyTo: reply == null
          ? null
          : ReplyRef(
              messageId: textOf(reply['messageId']) ?? '',
              senderId: textOf(reply['senderId']) ?? '',
              preview: textOf(reply['preview']) ?? '',
            ),
    );
  }

  @override
  Stream<List<Message>> watchLatest(
    String conversationId, {
    required int limit,
  }) => _db
      .collection('conversations/$conversationId/messages')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map(fromDoc).toList());

  @override
  Future<List<Message>> search(String conversationId, String token) async {
    final snap = await _db
        .collection('conversations/$conversationId/messages')
        .where('searchTokens', arrayContains: token)
        .orderBy('createdAt', descending: true)
        .limit(SearchPolicy.resultLimit)
        .get();
    return snap.docs.map(fromDoc).toList();
  }

  @override
  Future<int> indexMine(
    String conversationId,
    String uid, {
    int scanLimit = 500,
  }) async {
    final snap = await _db
        .collection('conversations/$conversationId/messages')
        .orderBy('createdAt', descending: true)
        .limit(scanLimit)
        .get();
    var batch = _db.batch();
    var pending = 0, total = 0;
    for (final d in snap.docs) {
      final data = d.data();
      if (data['senderId'] != uid ||
          data.containsKey('searchTokens') ||
          data['deletedForEveryone'] == true) {
        continue;
      }
      final m = fromDoc(d);
      final tokens = SearchPolicy.tokensFor(
        SearchPolicy.indexedText(
          type: m.type,
          text: m.text,
          fileName: m.attachments.firstOrNull?.name,
        ),
      );
      if (tokens.isEmpty) continue;
      batch.update(d.reference, {'searchTokens': tokens});
      total++;
      if (++pending == 400) {
        await batch.commit();
        batch = _db.batch();
        pending = 0;
      }
    }
    if (pending > 0) await batch.commit();
    return total;
  }

  @override
  Stream<Message?> watchMessage(String conversationId, String messageId) => _db
      .doc('conversations/$conversationId/messages/$messageId')
      .snapshots()
      .map((d) => d.exists ? fromDoc(d) : null);

  @override
  Future<void> sendText({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String text,
    ReplyRef? replyTo,
    List<String> mentions = const [],
  }) => _send(
    conversationId: conversationId,
    senderId: senderId,
    messageId: messageId,
    type: 'text',
    fields: {'text': text, if (mentions.isNotEmpty) 'mentions': mentions},
    preview: MessagePolicy.preview(text),
    replyTo: replyTo,
  );

  @override
  Future<void> sendImage({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    String? caption,
    ReplyRef? replyTo,
  }) {
    final text = caption == null ? null : MessagePolicy.normalizeText(caption);
    return _send(
      conversationId: conversationId,
      senderId: senderId,
      messageId: messageId,
      type: 'image',
      fields: {
        'attachments': [attachment.toMap()],
        'text': ?text,
      },
      preview: MessagePolicy.preview(MediaPolicy.previewFor(text)),
      replyTo: replyTo,
    );
  }

  @override
  Future<void> sendVoice({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  }) => _send(
    conversationId: conversationId,
    senderId: senderId,
    messageId: messageId,
    type: 'voice',
    fields: {
      'attachments': [attachment.toMap()],
    },
    preview: MediaPolicy.voicePreview(attachment.durationMs),
    replyTo: replyTo,
  );

  @override
  Future<void> sendFile({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Attachment attachment,
    ReplyRef? replyTo,
  }) => _send(
    conversationId: conversationId,
    senderId: senderId,
    messageId: messageId,
    type: 'file',
    fields: {
      'attachments': [attachment.toMap()],
    },
    preview: MessagePolicy.preview(
      MediaPolicy.documentPreview(attachment.name),
    ),
    replyTo: replyTo,
  );

  @override
  Future<void> sendLocation({
    required String conversationId,
    required String senderId,
    required String messageId,
    required SharedLocation location,
    ReplyRef? replyTo,
  }) => _send(
    conversationId: conversationId,
    senderId: senderId,
    messageId: messageId,
    type: 'location',
    fields: {'location': location.toMap()},
    preview: LocationPolicy.preview,
    replyTo: replyTo,
  );

  @override
  Future<void> forward({
    required String conversationId,
    required String senderId,
    required String messageId,
    required Message source,
    required List<Attachment> attachments,
  }) => _send(
    conversationId: conversationId,
    senderId: senderId,
    messageId: messageId,
    type: source.type.name,
    fields: {
      'forwarded': true,
      'text': ?source.text,
      if (attachments.isNotEmpty)
        'attachments': [for (final a in attachments) a.toMap()],
      if (source.location != null) 'location': source.location!.toMap(),
    },
    preview: MessagePolicy.summary(source),
  );

  @override
  Future<void> setReaction({
    required String conversationId,
    required String messageId,
    required String uid,
    required String? emoji,
  }) => _db.doc('conversations/$conversationId/messages/$messageId').update({
    'reactions.$uid': emoji ?? FieldValue.delete(),
  });

  @override
  Future<void> editText({
    required String conversationId,
    required String messageId,
    required String text,
    required bool wasLast,
  }) {
    final conv = _db.doc('conversations/$conversationId');
    final batch = _db.batch()
      ..update(conv.collection('messages').doc(messageId), {
        'text': text,
        'editedAt': FieldValue.serverTimestamp(),
        'searchTokens': SearchPolicy.tokensFor(text),
      });
    if (wasLast) {
      batch.update(conv, {'lastMessage.preview': MessagePolicy.preview(text)});
    }
    return batch.commit();
  }

  @override
  Future<void> deleteForEveryone({
    required String conversationId,
    required String messageId,
    required bool wasLast,
  }) {
    final conv = _db.doc('conversations/$conversationId');
    final batch = _db.batch()
      ..update(conv.collection('messages').doc(messageId), {
        'deletedForEveryone': true,
        'text': FieldValue.delete(),
        'attachments': FieldValue.delete(),
        'location': FieldValue.delete(),
        'mentions': FieldValue.delete(),
        'searchTokens': FieldValue.delete(),
      });
    // Only the preview changes; the rules check the rest of the summary is untouched.
    if (wasLast) {
      batch.update(conv, {'lastMessage.preview': MessagePolicy.deletedText});
    }
    return batch.commit();
  }

  /// Message + conversation summary + my read watermark in one batch (required by the rules).
  Future<void> _send({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String type,
    required Map<String, Object> fields,
    required String preview,
    ReplyRef? replyTo,
  }) {
    final conv = _db.doc('conversations/$conversationId');
    final attachments = fields['attachments'] as List<Object?>?;
    final tokens = SearchPolicy.tokensFor(
      SearchPolicy.indexedText(
        type: MessageType.values.asNameMap()[type] ?? MessageType.text,
        text: fields['text'] as String?,
        fileName: (attachments?.firstOrNull as Map?)?['name'] as String?,
      ),
    );
    final batch = _db.batch()
      ..set(conv.collection('messages').doc(messageId), {
        'senderId': senderId,
        'type': type,
        ...fields,
        if (tokens.isNotEmpty) 'searchTokens': tokens,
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
          'type': type,
          'preview': preview,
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
