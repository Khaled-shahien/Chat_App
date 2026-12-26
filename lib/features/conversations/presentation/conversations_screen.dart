import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/read_receipts.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/try_again.dart';
import '../../auth/presentation/sign_out.dart';
import '../../../core/failure.dart';
import '../../../core/time_format.dart';
import '../../../core/widgets/action_sheet.dart';
import '../../media/presentation/group_photo.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../invites/domain/invite.dart';
import '../../presence/domain/presence.dart';
import '../../presence/presentation/presence_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../chat/domain/hidden.dart';
import '../../chat/presentation/chat_providers.dart';
import '../domain/conversation.dart';
import '../domain/mute.dart';
import 'conversation_providers.dart';
import 'mute_actions.dart';
import '../../safety/domain/safety.dart';
import '../../safety/presentation/safety_providers.dart';
import '../../profile/presentation/profile_photo.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(conversationListProvider, (_, next) {
      if (next case AsyncData(:final value)) _reportDelivered(value);
    }, fireImmediately: true);
  }

  /// Newest message ids already reported as delivered (one write per new message).
  final _delivered = <String>{};

  /// Tells senders that their newest message reached this device (`lastDeliveredAt`).
  void _reportDelivered(List<ConversationListItem> items) {
    final me = ref.read(currentUidProvider);
    final repo = ref.read(conversationRepositoryProvider);
    for (final item in items) {
      final c = item.conversation;
      if (!DeliveryPolicy.needsDelivered(c, item.state, me)) continue;
      if (!_delivered.add('${c.id}/${c.lastMessage!.id}')) continue;
      repo.markDelivered(c.id, me).catchError((Object _) {});
    }
  }

  /// Asks for an invite link (or code) and opens its join screen.
  Future<void> _joinWithLink() async {
    final input = await showDialog<String>(
      context: context,
      builder: (_) => const _JoinLinkDialog(),
    );
    if (input == null || !mounted) return;
    final code = InviteLinks.parse(input);
    if (code == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That is not an invite link.')),
      );
      return;
    }
    context.push('/join/$code');
  }

  Future<void> _signOut() async {
    final ok = await confirmAction(
      context,
      title: 'Sign out?',
      body: 'You will need your email and password to come back. Your chats stay in your account.',
      action: 'Sign out',
      actionKey: const Key('confirmSignOut'),
    );
    if (ok && mounted) await signOut(ref);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(conversationListProvider);
    final me = ref.watch(myProfileProvider).value;
    return PopScope(
      // Back from the archived chats goes to the chats, not out of the app.
      canPop: !_showArchived,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _showArchived = false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_showArchived ? 'Archived' : 'Chats'),
          leading: _showArchived
              ? IconButton(
                  tooltip: 'Back',
                  icon: const BackButtonIcon(),
                  onPressed: () => setState(() => _showArchived = false),
                )
              : null,
          actions: [
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) => switch (v) {
                'signOut' => _signOut(),
                'privacy' => context.push('/privacy'),
                'starred' => context.push('/starred'),
                'profile' => context.push('/profile'),
                'join' => _joinWithLink(),
                _ => null,
              },
              itemBuilder: (_) => [
                if (me != null)
                  PopupMenuItem(enabled: false, child: Text('@${me.username}')),
                const PopupMenuItem(value: 'profile', child: Text('Profile')),
                const PopupMenuItem(
                  value: 'starred',
                  child: Text('Starred messages'),
                ),
                const PopupMenuItem(
                  value: 'join',
                  child: Text('Join with link'),
                ),
                const PopupMenuItem(value: 'privacy', child: Text('Privacy')),
                const PopupMenuItem(value: 'signOut', child: Text('Sign out')),
              ],
            ),
          ],
        ),
        floatingActionButton: _showArchived
            ? null
            : FloatingActionButton(
                tooltip: 'New chat',
                onPressed: () => context.push('/new-chat'),
                child: const Icon(Icons.edit_outlined),
              ),
        body: switch (list) {
          AsyncData(:final value) => _buildList(value),
          AsyncError(:final error) => TryAgain(
            message: describeFailure(error),
            onPressed: () {
              // Either of the two may be the one that failed.
              ref.invalidate(myConversationsProvider);
              ref.invalidate(myMemberStatesProvider);
            },
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  void _loadMoreSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) ref.read(myConversationsProvider.notifier).loadMore();
  });

  Widget _buildList(List<ConversationListItem> all) {
    final archivedCount = all.where((i) => i.archived).length;
    final items = all.where((i) => i.archived == _showArchived).toList();
    // Everything loaded so far is on the other side of the archive: look further.
    if (items.isEmpty) _loadMoreSoon();
    if (items.isEmpty && archivedCount == 0) {
      return _Message(
        icon: Icons.forum_outlined,
        text: 'No chats yet.\nFind someone by name or username to start one.',
        action: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: FilledButton.icon(
            key: const Key('firstChat'),
            onPressed: () => context.push('/new-chat'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Start a chat'),
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length + (!_showArchived && archivedCount > 0 ? 1 : 0),
      itemBuilder: (context, i) {
        if (!_showArchived && archivedCount > 0) {
          if (i == 0) {
            return ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: Text('Archived ($archivedCount)'),
              onTap: () => setState(() => _showArchived = true),
            );
          }
          i -= 1;
        }
        if (i == items.length - 1) {
          // The last row is on screen: get the next page, if there is one.
          _loadMoreSoon();
        }
        return ConversationTile(item: items[i]);
      },
    );
  }
}

class ConversationTile extends ConsumerWidget {
  const ConversationTile({super.key, required this.item});

  final ConversationListItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    final c = item.conversation;
    final title = c.isGroup
        ? (c.name ?? 'Group')
        : ref.watch(displayNameProvider(c.otherMember(me)));
    final unread =
        ref
            .watch(
              unreadCountProvider((
                conversationId: c.id,
                lastActivityAt: c.lastActivityAt,
                lastReadAt: ReadReceiptsPolicy.latest(
                  // Someone new to a group has read nothing yet; what was written before they
                  // came is history, not unread messages.
                  item.state?.lastReadAt ?? item.state?.joinedAt,
                  ref.watch(privateReadsProvider).value?[c.id],
                ),
              )),
            )
            .value ??
        0;
    final markedUnread = item.state?.markedUnread ?? false;
    final muted = item.state?.isMuted(DateTime.now()) ?? false;
    final last = c.lastMessage;
    final theme = Theme.of(context);
    final emphasize = unread > 0 || markedUnread;
    final String senderPrefix;
    if (last == null) {
      senderPrefix = '';
    } else if (last.senderId == me) {
      senderPrefix = 'You: ';
    } else if (c.isGroup) {
      final n =
          ref.watch(profileProvider(last.senderId)).value?.displayName ??
          (ref.watch(profileProvider(last.senderId)).hasValue
              ? deletedAccountName
              : null);
      senderPrefix = n == null
          ? ''
          : n == deletedAccountName
          ? '$n: '
          : '${n.split(' ').first}: ';
    } else {
      senderPrefix = '';
    }
    final hiddenLast =
        last != null &&
        BlockPolicy.hides(
          isGroup: c.isGroup,
          senderId: last.senderId,
          me: me,
          blocked: ref.watch(blockedUidsProvider).value ?? const {},
        );
    final (hiddenIds, cleared) = ref.watch(listHiddenProvider);
    final removedForMe =
        last != null &&
        HiddenView(
          ids: {
            for (final key in hiddenIds)
              if (key.startsWith('${c.id}_')) key.substring(c.id.length + 1),
          },
          clearedAt: cleared[c.id],
        ).hides(last.id, last.createdAt);
    final preview = last == null
        ? (c.isGroup ? 'Group created' : 'Say hello 👋')
        : removedForMe
        ? ''
        : hiddenLast
        ? BlockPolicy.hiddenMessage
        : '$senderPrefix${last.preview}';
    final typers = BlockPolicy.visibleTypers(
      ref.watch(typingUsersProvider(c.typingKey)).value ?? const [],
      ref.watch(blockedUidsProvider).value ?? const {},
    );
    final typing = TypingPolicy.label([
      for (final uid in typers)
        ref.watch(profileProvider(uid)).value?.displayName.split(' ').first ??
            '…',
    ], group: c.isGroup);

    return ListTile(
      leading: c.isGroup
          ? GroupPhotoAvatar(label: title, photoPath: c.photoPath)
          : UserAvatar(uid: c.otherMember(me), label: title),
      title: Row(
        children: [
          Expanded(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (muted)
            Icon(Icons.volume_off, size: 16, color: theme.colorScheme.outline),
          if (item.pinned)
            Icon(Icons.push_pin, size: 16, color: theme.colorScheme.outline),
        ],
      ),
      subtitle: Text(
        typing ?? preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: typing != null
            ? TextStyle(
                color: theme.colorScheme.primary,
                fontStyle: FontStyle.italic,
              )
            : emphasize
            ? const TextStyle(fontWeight: FontWeight.w600)
            : null,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            listTimestamp(c.lastActivityAt),
            style: theme.textTheme.labelSmall?.copyWith(
              color: emphasize
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 4),
          if (emphasize)
            Badge(
              label: Text(
                unread > 99
                    ? '99+'
                    : unread > 0
                    ? '$unread'
                    : '',
              ),
              backgroundColor: muted
                  ? theme.colorScheme.outline
                  : theme.colorScheme.primary,
              smallSize: 10,
            ),
        ],
      ),
      onTap: () => context.push('/conversation/${c.id}'),
      onLongPress: () => _showActions(context, ref, me),
    );
  }

  void _showActions(BuildContext context, WidgetRef ref, String me) {
    final repo = ref.read(conversationRepositoryProvider);
    final id = item.conversation.id;
    final muted = item.state?.isMuted(DateTime.now()) ?? false;
    Future<void> update(Map<String, Object?> changes) async {
      Navigator.of(context).pop();
      try {
        await repo.updateMyState(id, me, changes);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(describeFailure(e))));
        }
      }
    }

    showActionSheet<void>(
      context: context,
      children: (_) => [
        ListTile(
          leading: Icon(item.pinned ? Icons.push_pin_outlined : Icons.push_pin),
          title: Text(item.pinned ? 'Unpin' : 'Pin'),
          onTap: () => update({'pinned': !item.pinned}),
        ),
        ListTile(
          key: const Key('listMute'),
          leading: Icon(muted ? Icons.volume_up : Icons.volume_off),
          title: Text(muted ? 'Unmute' : 'Mute notifications…'),
          subtitle: muted
              ? Text(MutePolicy.label(item.state!.mutedUntil!, DateTime.now()))
              : null,
          onTap: () {
            Navigator.of(context).pop();
            muted ? unmute(context, ref, id) : pickMute(context, ref, id);
          },
        ),
        ListTile(
          leading: const Icon(Icons.mark_chat_unread_outlined),
          title: const Text('Mark as unread'),
          onTap: () => update({'markedUnread': true}),
        ),
        ListTile(
          leading: Icon(
            item.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
          ),
          title: Text(item.archived ? 'Unarchive' : 'Archive'),
          onTap: () => update({'archived': !item.archived}),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: color),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _JoinLinkDialog extends StatefulWidget {
  const _JoinLinkDialog();

  @override
  State<_JoinLinkDialog> createState() => _JoinLinkDialogState();
}

class _JoinLinkDialogState extends State<_JoinLinkDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Join with link'),
    content: TextField(
      key: const Key('joinLinkField'),
      controller: _controller,
      autofocus: true,
      decoration: const InputDecoration(hintText: 'Paste the invite link'),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        key: const Key('joinLinkOpen'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Open'),
      ),
    ],
  );
}
