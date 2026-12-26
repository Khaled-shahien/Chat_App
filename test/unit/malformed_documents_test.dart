import 'package:chat/features/chat/data/firestore_message_repository.dart';
import 'package:chat/features/chat/domain/message.dart';
import 'package:chat/features/conversations/data/firestore_conversation_repository.dart';
import 'package:chat/features/profile/data/firestore_profile_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every document comes from another person's device. One field of the wrong type used to throw
/// inside the stream, so the chat never opened again for any of its members.
void main() {
  // Each value is wrong for at least most of the fields it is put in.
  const wrong = <Object?>[
    null,
    7,
    1.5,
    true,
    'text',
    ['a', 1, null],
    {'a': 1, 'messageId': 3, 'preview': <String>[]},
  ];

  test('a message with any field of the wrong type still reads', () {
    const fields = [
      'senderId',
      'type',
      'text',
      'createdAt',
      'editedAt',
      'deletedForEveryone',
      'forwarded',
      'attachments',
      'location',
      'event',
      'reactions',
      'replyTo',
      'mentions',
    ];
    for (final field in fields) {
      for (final value in wrong) {
        final m = FirestoreMessageRepository.fromData('m1', {
          'senderId': 'a',
          'type': 'text',
          'text': 'hello',
          field: value,
        });
        expect(m.id, 'm1', reason: '$field: $value');
      }
    }
  });

  test('bad parts inside attachments, replies and events read as missing', () {
    final m = FirestoreMessageRepository.fromData('m1', {
      'senderId': 'a',
      'type': 'image',
      'attachments': [
        'not a map',
        {
          'storagePath': 4,
          'mime': 1,
          'size': 'big',
          'width': double.nan,
          'name': <String>[],
          'waveform': 'loud',
        },
      ],
      'replyTo': {'messageId': 'm0', 'senderId': 9, 'preview': null},
      'event': {'action': 'add', 'target': 5, 'name': false},
    });
    final a = m.attachments.single;
    expect(a.storagePath, '');
    expect(a.size, 0);
    expect(a.width, isNull);
    expect(a.waveform, isEmpty);
    expect(m.replyTo!.messageId, 'm0');
    expect(m.replyTo!.preview, '');
    expect(m.event!.target, isNull);
  });

  test('numbers that are not numbers are left out everywhere', () {
    for (final bad in [double.nan, double.infinity, -double.infinity]) {
      final m = FirestoreMessageRepository.fromData('m1', {
        'senderId': 'a',
        'type': 'voice',
        'attachments': [
          {
            'storagePath': 'c/m1/voice.m4a',
            'mime': 'audio/mp4',
            'size': bad,
            'width': bad,
            'height': bad,
            'durationMs': bad,
            'waveform': [10, bad, 20],
          },
        ],
        'location': {'lat': bad, 'lng': 1, 'accuracy': bad},
      });
      expect(m.attachments.single.waveform, [10, 20], reason: '$bad');
      expect(m.attachments.single.durationMs, isNull, reason: '$bad');
      expect(m.location, isNull, reason: '$bad');
    }
  });

  test('a good message keeps every field', () {
    final at = DateTime.utc(2026, 12, 26, 10);
    final m = FirestoreMessageRepository.fromData('m1', {
      'senderId': 'a',
      'type': 'voice',
      'createdAt': Timestamp.fromDate(at),
      'forwarded': true,
      'attachments': [
        {
          'storagePath': 'c/m1/voice.m4a',
          'mime': 'audio/mp4',
          'size': 10,
          'durationMs': 1500,
          'waveform': [1, 200],
        },
      ],
      'replyTo': {'messageId': 'm0', 'senderId': 'b', 'preview': 'Hi'},
      'reactions': {'b': '👍', 'c': 3},
    }, pending: true);
    expect(m.type, MessageType.voice);
    expect(m.createdAt!.toUtc(), at);
    expect(m.forwarded, isTrue);
    expect(m.pending, isTrue);
    expect(m.attachments.single.durationMs, 1500);
    expect(m.attachments.single.waveform, [1, 100]);
    expect(m.replyTo!.senderId, 'b');
    expect(m.reactions, {'b': '👍'});
  });

  test('chats, members and profiles read with wrong types too', () {
    const conversation = [
      'type',
      'memberIds',
      'typingKey',
      'name',
      'description',
      'permissions',
      'photoPath',
      'inviteCode',
      'ownerId',
      'lastActivityAt',
      'pinnedMessageIds',
      'lastMessage',
    ];
    const member = [
      'uid',
      'role',
      'lastReadAt',
      'lastDeliveredAt',
      'joinedAt',
      'pinned',
      'archived',
      'markedUnread',
      'mutedUntil',
    ];
    const profile = ['displayName', 'username', 'photoPath', 'bio'];
    for (final value in wrong) {
      for (final field in conversation) {
        final c = FirestoreConversationRepository.fromData('c1', {
          field: value,
        });
        expect(c.id, 'c1', reason: '$field: $value');
      }
      for (final field in member) {
        final m = FirestoreConversationRepository.memberFromData('u1', {
          field: value,
        }, conversationId: 'c1');
        expect(m.conversationId, 'c1', reason: '$field: $value');
      }
      for (final field in profile) {
        final p = FirestoreProfileRepository.fromData('u1', {field: value});
        expect(p.uid, 'u1', reason: '$field: $value');
      }
    }
    final c = FirestoreConversationRepository.fromData('c1', {
      'memberIds': ['a', 2, 'b'],
      'lastMessage': {'id': 1, 'preview': 'Hi', 'type': 5},
    });
    expect(c.memberIds, ['a', 'b']);
    expect(c.lastMessage!.preview, 'Hi');
    expect(c.lastMessage!.type, 'text');
  });
}
