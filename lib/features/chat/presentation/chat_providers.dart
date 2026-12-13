import '../../../core/failure.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../media/presentation/media_providers.dart';
import '../data/firestore_message_repository.dart';
import '../data/notify_client.dart';
import '../domain/message.dart';
import '../domain/reactions.dart';
import '../domain/message_repository.dart';

final messageRepositoryProvider = Provider<MessageRepository>(
  (ref) => FirestoreMessageRepository(ref.watch(firestoreProvider)),
);

final notifyClientProvider = Provider<NotifyClient>(
  (ref) =>
      NotifyClient(idToken: () => ref.read(authRepositoryProvider).idToken()),
);

/// Messages of one conversation, with a growing page window.
class ChatMessages extends StreamNotifier<List<Message>> {
  ChatMessages(this.conversationId);

  final String conversationId;
  static const pageSize = 30;
  int _limit = pageSize;
  bool _exhausted = false;

  bool get hasMore => !_exhausted;

  @override
  Stream<List<Message>> build() => ref
      .watch(messageRepositoryProvider)
      .watchLatest(conversationId, limit: _limit)
      .map((list) {
        _exhausted = list.length < _limit;
        return list;
      });

  /// Extends the window by one page when the user scrolls to the oldest message.
  void loadOlder() {
    if (_exhausted || state.isLoading) return;
    _limit += pageSize;
    ref.invalidateSelf();
  }
}

final chatMessagesProvider = StreamNotifierProvider.autoDispose
    .family<ChatMessages, List<Message>, String>(ChatMessages.new);

/// Sends messages: optimistic local write, then a best-effort push via `notify`.
class ChatSender {
  ChatSender(this._ref);

  final Ref _ref;

  /// Returns false when the text is empty or too long (nothing is sent). [onRejected] runs if
  /// the server refuses the write (for example a block in a direct chat); the local copy is then
  /// rolled back by Firestore.
  bool sendText(
    String conversationId,
    String raw, {
    ReplyRef? replyTo,
    void Function()? onRejected,
  }) {
    final text = MessagePolicy.normalizeText(raw);
    if (text == null) return false;
    final id = _ref.read(idGeneratorProvider)();
    final me = _ref.read(currentUidProvider);
    final notify = _ref.read(notifyClientProvider);
    // Not awaited: Firestore applies the write locally at once and syncs when online.
    unawaited(
      _ref
          .read(messageRepositoryProvider)
          .sendText(
            conversationId: conversationId,
            senderId: me,
            messageId: id,
            text: text,
            replyTo: replyTo,
          )
          .then(
            (_) => notify.notify(conversationId: conversationId, messageId: id),
          )
          .catchError((Object e) {
            if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
            return false;
          }),
    );
    return true;
  }

  /// Sends a location the user confirmed. Returns false (nothing sent) when it is invalid.
  bool sendLocation(
    String conversationId,
    SharedLocation location, {
    ReplyRef? replyTo,
    void Function()? onRejected,
  }) {
    if (!LocationPolicy.isValid(location)) return false;
    final id = _ref.read(idGeneratorProvider)();
    final notify = _ref.read(notifyClientProvider);
    unawaited(
      _ref
          .read(messageRepositoryProvider)
          .sendLocation(
            conversationId: conversationId,
            senderId: _ref.read(currentUidProvider),
            messageId: id,
            location: location,
            replyTo: replyTo,
          )
          .then(
            (_) => notify.notify(conversationId: conversationId, messageId: id),
          )
          .catchError((Object e) {
            if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
            return false;
          }),
    );
    return true;
  }

  /// Toggles my reaction: tapping the emoji I already chose removes it, any other replaces it.
  /// Returns at once (shown locally, synced when online); [onRejected] runs if the server
  /// refuses, for example after a block.
  void react(
    String conversationId,
    Message message,
    String emoji, {
    void Function()? onRejected,
  }) {
    final me = _ref.read(currentUidProvider);
    unawaited(
      _ref
          .read(messageRepositoryProvider)
          .setReaction(
            conversationId: conversationId,
            messageId: message.id,
            uid: me,
            emoji: ReactionPolicy.toggle(message.reactions[me], emoji),
          )
          .catchError((Object e) {
            if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
          }),
    );
  }

  /// Saves a new text for my message. Like [sendText] it returns at once (Firestore shows the
  /// edit locally and syncs when online); false when the text is empty, too long or unchanged.
  /// [onRejected] runs if the server refuses it, for example after the 15-minute window.
  bool editText(
    String conversationId,
    Message message,
    String raw, {
    required bool wasLast,
    void Function()? onRejected,
  }) {
    final text = MessagePolicy.normalizeText(raw);
    if (text == null || text == message.text) return false;
    unawaited(
      _ref
          .read(messageRepositoryProvider)
          .editText(
            conversationId: conversationId,
            messageId: message.id,
            text: text,
            wasLast: wasLast,
          )
          .catchError((Object e) {
            if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
          }),
    );
    return true;
  }

  /// Deletes my message for everyone, then removes its stored files. Throws if the server
  /// refuses (for example the hour has passed); file removal is best effort, since the server
  /// already refuses download links for deleted messages.
  Future<void> deleteForEveryone(
    String conversationId,
    Message message, {
    required bool wasLast,
  }) async {
    await _ref
        .read(messageRepositoryProvider)
        .deleteForEveryone(
          conversationId: conversationId,
          messageId: message.id,
          wasLast: wasLast,
        );
    final media = _ref.read(mediaRepositoryProvider);
    for (final a in message.attachments) {
      try {
        await media.delete(a.storagePath);
      } catch (_) {}
    }
  }

  Future<void> markRead(String conversationId, {String? lastMessageId}) => _ref
      .read(conversationRepositoryProvider)
      .markRead(
        conversationId,
        _ref.read(currentUidProvider),
        lastMessageId: lastMessageId,
      )
      .catchError((Object _) {});
}

final chatSenderProvider = Provider<ChatSender>(ChatSender.new);
