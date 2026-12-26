import '../../../core/failure.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/read_receipts.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../media/presentation/media_providers.dart';
import '../data/firestore_hidden_repository.dart';
import '../data/firestore_message_repository.dart';
import '../data/firestore_star_repository.dart';
import '../data/notify_client.dart';
import '../domain/hidden.dart';
import '../domain/forwarding.dart';
import '../domain/message.dart';
import '../domain/reactions.dart';
import '../domain/search.dart';
import '../domain/starred.dart';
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

/// Remembers on this device which chats already had my older messages indexed for search.
class SearchIndexMarks {
  Future<bool> isDone(String key) async =>
      (await SharedPreferences.getInstance()).getBool('searchIndexed:$key') ??
      false;

  Future<void> markDone(String key) async =>
      (await SharedPreferences.getInstance()).setBool(
        'searchIndexed:$key',
        true,
      );
}

final searchIndexMarksProvider = Provider<SearchIndexMarks>(
  (ref) => SearchIndexMarks(),
);

/// Searches one chat: indexes my own older messages once per device (best effort), then asks
/// Firestore for the longest query word and keeps the messages that hold every word.
class MessageSearch {
  MessageSearch(this._ref);

  final Ref _ref;
  final _indexing = <String, Future<void>>{};

  Future<void> _ensureIndexed(String conversationId) {
    final me = _ref.read(currentUidProvider);
    final key = '$me:$conversationId';
    return _indexing[key] ??= () async {
      final marks = _ref.read(searchIndexMarksProvider);
      try {
        if (await marks.isDone(key)) return;
        await _ref
            .read(messageRepositoryProvider)
            .indexMine(conversationId, me);
        await marks.markDone(key);
      } catch (_) {
        // Offline or refused: search still works for indexed messages; retry next time.
        _indexing.remove(key);
      }
    }();
  }

  /// Starts indexing early (when the search screen opens) so the first query finds more.
  void prepare(String conversationId) =>
      unawaited(_ensureIndexed(conversationId));

  Future<List<Message>> search(String conversationId, String query) async {
    final token = SearchPolicy.queryToken(query);
    if (token == null) return const [];
    await _ensureIndexed(conversationId);
    final hits = await _ref
        .read(messageRepositoryProvider)
        .search(conversationId, token);
    return [
      for (final m in hits)
        if (SearchPolicy.matches(m, query)) m,
    ];
  }
}

final messageSearchProvider = Provider<MessageSearch>(MessageSearch.new);

final starRepositoryProvider = Provider<StarRepository>(
  (ref) => FirestoreStarRepository(ref.watch(firestoreProvider)),
);

/// Messages I starred, newest first.
final myStarsProvider = StreamProvider.autoDispose<List<StarredRef>>(
  (ref) =>
      ref.watch(starRepositoryProvider).watchAll(ref.watch(currentUidProvider)),
);

/// Ids of the messages I starred in one chat, for the star in their bubbles.
final starredInProvider = StreamProvider.autoDispose
    .family<Set<String>, String>(
      (ref, conversationId) => ref
          .watch(starRepositoryProvider)
          .watchIn(ref.watch(currentUidProvider), conversationId),
    );

final hiddenRepositoryProvider = Provider<HiddenRepository>(
  (ref) => FirestoreHiddenRepository(ref.watch(firestoreProvider)),
);

final _clearedProvider = StreamProvider.autoDispose<Map<String, DateTime>>(
  (ref) => ref
      .watch(hiddenRepositoryProvider)
      .watchCleared(ref.watch(currentUidProvider)),
);

/// What I deleted for me or cleared in one chat.
final hiddenViewProvider = Provider.autoDispose.family<HiddenView, String>((
  ref,
  cid,
) {
  final ids = ref.watch(_hiddenInProvider(cid)).value ?? const <String>{};
  final cleared = ref.watch(_clearedProvider).value?[cid];
  return HiddenView(ids: ids, clearedAt: cleared);
});

final _hiddenInProvider = StreamProvider.autoDispose
    .family<Set<String>, String>(
      (ref, cid) => ref
          .watch(hiddenRepositoryProvider)
          .watchIn(ref.watch(currentUidProvider), cid),
    );

/// For chat list previews: `{cid}_{mid}` of every message I hid, and my cleared times.
final listHiddenProvider =
    Provider.autoDispose<(Set<String>, Map<String, DateTime>)>((ref) {
      final ids = ref.watch(_allHiddenProvider).value ?? const <String>{};
      return (
        ids,
        ref.watch(_clearedProvider).value ?? const <String, DateTime>{},
      );
    });

final _allHiddenProvider = StreamProvider.autoDispose<Set<String>>(
  (ref) => ref
      .watch(hiddenRepositoryProvider)
      .watchAll(ref.watch(currentUidProvider)),
);

/// One message, live (null once it no longer exists): pins and starred messages.
final messageProvider = StreamProvider.autoDispose
    .family<Message?, ({String conversationId, String messageId})>(
      (ref, key) => ref
          .watch(messageRepositoryProvider)
          .watchMessage(key.conversationId, key.messageId),
    );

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
    List<String> mentions = const [],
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
            mentions: mentions,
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

  /// Forwards [source] from [fromConversationId] to up to [ForwardPolicy.maxTargets] chats.
  /// Files are copied into each chat by the server first (that part needs a connection); the
  /// message itself is then written like [sendText], shown at once and synced when online.
  /// Returns how many chats it could not be sent to right away; [onRejected] runs for each
  /// chat whose server refuses the write later (for example a block).
  Future<int> forward(
    String fromConversationId,
    Message source,
    List<String> conversationIds, {
    void Function()? onRejected,
  }) async {
    final targets = conversationIds.take(ForwardPolicy.maxTargets).toList();
    if (!ForwardPolicy.canForward(source)) return targets.length;
    final me = _ref.read(currentUidProvider);
    final notify = _ref.read(notifyClientProvider);
    final messages = _ref.read(messageRepositoryProvider);
    var failed = 0;
    for (final cid in targets) {
      final id = _ref.read(idGeneratorProvider)();
      var attachments = const <Attachment>[];
      if (source.attachments.isNotEmpty) {
        try {
          final paths = await _ref
              .read(mediaRepositoryProvider)
              .forwardFiles(
                fromConversationId: fromConversationId,
                fromMessageId: source.id,
                toConversationId: cid,
                toMessageId: id,
              );
          if (paths.length != source.attachments.length) {
            throw StateError('paths');
          }
          attachments = [
            for (var i = 0; i < paths.length; i++)
              source.attachments[i].withPath(paths[i]),
          ];
        } catch (_) {
          failed++;
          continue;
        }
      }
      unawaited(
        messages
            .forward(
              conversationId: cid,
              senderId: me,
              messageId: id,
              source: source,
              attachments: attachments,
            )
            .then((_) => notify.notify(conversationId: cid, messageId: id))
            .catchError((Object e) {
              if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
              return false;
            }),
      );
    }
    return failed;
  }

  /// Stars or unstars a message for me. Shown at once and synced when online; [onRejected]
  /// runs if the server refuses (for example I was removed from the chat).
  void setStarred(
    String conversationId,
    String messageId, {
    required bool starred,
    void Function()? onRejected,
  }) {
    final repo = _ref.read(starRepositoryProvider);
    final me = _ref.read(currentUidProvider);
    unawaited(
      (starred
              ? repo.star(me, conversationId, messageId)
              : repo.unstar(me, conversationId, messageId))
          .catchError((Object e) {
            if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
          }),
    );
  }

  /// Pins [messageId] first in [current] (the oldest pin drops off when full), or unpins it.
  /// Shown at once and synced when online; [onRejected] runs if the server refuses.
  void setPinned(
    String conversationId,
    List<String> current,
    String messageId, {
    required bool pinned,
    void Function()? onRejected,
  }) {
    final next = pinned
        ? PinPolicy.pin(current, messageId)
        : PinPolicy.unpin(current, messageId);
    unawaited(
      _ref
          .read(conversationRepositoryProvider)
          .setPinned(conversationId, next)
          .catchError((Object e) {
            if (AppFailure.from(e) is PermissionFailure) onRejected?.call();
          }),
    );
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

  /// With read receipts off, a direct chat is marked read privately (see [ReadReceiptsPolicy]).
  Future<void> markRead(
    String conversationId, {
    required bool isGroup,
    String? lastMessageId,
  }) async {
    final uid = _ref.read(currentUidProvider);
    final conversations = _ref.read(conversationRepositoryProvider);
    final receipts = _ref.read(readReceiptsRepositoryProvider);
    try {
      final enabled = await _ref.read(readReceiptsEnabledProvider.future);
      if (ReadReceiptsPolicy.sharesReads(enabled: enabled, isGroup: isGroup)) {
        await conversations.markRead(
          conversationId,
          uid,
          lastMessageId: lastMessageId,
        );
      } else {
        await receipts.markReadPrivately(conversationId, uid);
      }
    } catch (_) {}
  }
}

final chatSenderProvider = Provider<ChatSender>(ChatSender.new);
