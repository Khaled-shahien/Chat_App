import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../safety/presentation/safety_providers.dart';
import '../data/firestore_conversation_repository.dart';
import '../data/firestore_read_receipts_repository.dart';
import '../domain/conversation.dart';
import '../domain/conversation_repository.dart';
import '../domain/read_receipts.dart';

final conversationRepositoryProvider = Provider<ConversationRepository>(
  (ref) => FirestoreConversationRepository(ref.watch(firestoreProvider)),
);

final readReceiptsRepositoryProvider = Provider<ReadReceiptsRepository>(
  (ref) => FirestoreReadReceiptsRepository(ref.watch(firestoreProvider)),
);

/// My read receipts setting (on until loaded otherwise).
final readReceiptsEnabledProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(readReceiptsRepositoryProvider)
      .watchEnabled(ref.watch(currentUidProvider)),
);

/// Chats I read with receipts off, by conversation id.
final privateReadsProvider = StreamProvider<Map<String, DateTime>>(
  (ref) => ref
      .watch(readReceiptsRepositoryProvider)
      .watchPrivateReads(ref.watch(currentUidProvider)),
);

/// My chats, newest activity first, with a window that grows as I scroll.
class MyConversations extends StreamNotifier<List<Conversation>> {
  static const pageSize = 50;
  int _limit = pageSize;
  bool _exhausted = false;

  @override
  Stream<List<Conversation>> build() => ref
      .watch(conversationRepositoryProvider)
      .watchMine(ref.watch(currentUidProvider), limit: _limit)
      .map((list) {
        _exhausted = list.length < _limit;
        return list;
      });

  /// Extends the window by one page. Called when the end of the list is on screen.
  void loadMore() {
    if (_exhausted || state.isLoading) return;
    _limit += pageSize;
    ref.invalidateSelf();
  }
}

final myConversationsProvider =
    StreamNotifierProvider<MyConversations, List<Conversation>>(
      MyConversations.new,
    );

final myMemberStatesProvider = StreamProvider<Map<String, MemberState>>(
  (ref) => ref
      .watch(conversationRepositoryProvider)
      .watchMyStates(ref.watch(currentUidProvider)),
);

final conversationProvider = StreamProvider.autoDispose
    .family<Conversation?, String>(
      (ref, id) => ref.watch(conversationRepositoryProvider).watch(id),
    );

final conversationMembersProvider = StreamProvider.autoDispose
    .family<List<MemberState>, String>(
      (ref, id) => ref.watch(conversationRepositoryProvider).watchMembers(id),
    );

/// Key for unread counting: re-queried only when activity or my watermark moves.
typedef UnreadKey = ({
  String conversationId,
  DateTime? lastActivityAt,
  DateTime? lastReadAt,
});

final unreadCountProvider = FutureProvider.autoDispose.family<int, UnreadKey>((
  ref,
  key,
) async {
  final activity = key.lastActivityAt;
  final read = key.lastReadAt;
  if (activity == null || (read != null && !activity.isAfter(read))) return 0;
  return ref
      .watch(conversationRepositoryProvider)
      .countUnread(
        key.conversationId,
        me: ref.watch(currentUidProvider),
        since: read,
      );
});

/// The people in my chats, without those I blocked: most new chats and groups are with them.
/// First those I write to directly, then the members of groups; the most recent chat first.
/// At most [mostKnownPeople], because each one is a profile to load.
final knownPeopleProvider = Provider.autoDispose<List<String>>((ref) {
  final not = {
    ref.watch(currentUidProvider),
    ...?ref.watch(blockedUidsProvider).value,
  };
  final chats = ref.watch(myConversationsProvider).value ?? const [];
  final people = {
    for (final c in chats)
      if (!c.isGroup) ...c.memberIds,
    for (final c in chats)
      if (c.isGroup) ...c.memberIds,
  };
  return people.difference(not).take(mostKnownPeople).toList();
});

const mostKnownPeople = 30;

/// Conversation list rows (without unread counts, which load per row).
final conversationListProvider =
    Provider<AsyncValue<List<ConversationListItem>>>((ref) {
      final conversations = ref.watch(myConversationsProvider);
      final states = ref.watch(myMemberStatesProvider);
      return switch ((conversations, states)) {
        (AsyncData(value: final convs), AsyncData(value: final st)) =>
          AsyncData(
            sortConversationList([
              for (final c in convs)
                ConversationListItem(conversation: c, state: st[c.id]),
            ]),
          ),
        (AsyncError(:final error, :final stackTrace), _) ||
        (
          _,
          AsyncError(:final error, :final stackTrace),
        ) => AsyncError(error, stackTrace),
        _ => const AsyncLoading(),
      };
    });
