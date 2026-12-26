import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/failure.dart';
import '../../../core/widgets/try_again.dart';
import '../../../core/time_format.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/message.dart';
import '../domain/starred.dart';
import 'chat_providers.dart';

/// Every message I starred, newest star first. Tapping one opens its chat at that message.
class StarredScreen extends ConsumerWidget {
  const StarredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stars = ref.watch(myStarsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Starred messages')),
      body: switch (stars) {
        AsyncData(:final value) when value.isEmpty => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'No starred messages. Long-press a message and choose Star to '
              'find it here later.',
              key: const Key('starredEmpty'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        AsyncData(:final value) => ListView.separated(
          itemCount: value.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, i) => StarredTile(star: value[i]),
        ),
        AsyncError(:final error) => TryAgain(
          message: describeFailure(error),
          onPressed: () => ref.invalidate(myStarsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class StarredTile extends ConsumerWidget {
  const StarredTile({super.key, required this.star});

  final StarredRef star;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    final theme = Theme.of(context);
    final conv = ref.watch(conversationProvider(star.conversationId)).value;
    final message = ref.watch(
      messageProvider((
        conversationId: star.conversationId,
        messageId: star.messageId,
      )),
    );
    // Not readable any more (I left the chat), gone, or deleted for everyone.
    final m = message.value;
    final unavailable =
        message.hasError ||
        (message.hasValue && (m == null || m.deletedForEveryone));

    final chatTitle = conv == null
        ? ''
        : conv.isGroup
        ? (conv.name ?? 'Group')
        : ref.watch(displayNameProvider(conv.otherMember(me)));
    final sender = m == null
        ? ''
        : m.senderId == me
        ? 'You'
        : ref.watch(displayNameProvider(m.senderId));

    return ListTile(
      key: Key('starred_${star.messageId}'),
      title: Text(
        [sender, chatTitle].where((s) => s.isNotEmpty).join(' › '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelLarge,
      ),
      subtitle: Text(
        unavailable
            ? 'This message is no longer available.'
            : m == null
            ? '…'
            : MessagePolicy.summary(m),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: unavailable
            ? TextStyle(
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.outline,
              )
            : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m?.createdAt != null)
            Text(
              listTimestamp(m!.createdAt),
              style: theme.textTheme.labelSmall,
            ),
          IconButton(
            key: Key('unstar_${star.messageId}'),
            tooltip: 'Unstar',
            icon: const Icon(Icons.star),
            color: theme.colorScheme.primary,
            onPressed: () => ref
                .read(chatSenderProvider)
                .setStarred(
                  star.conversationId,
                  star.messageId,
                  starred: false,
                ),
          ),
        ],
      ),
      onTap: unavailable
          ? null
          : () => context.push(
              '/conversation/${star.conversationId}'
              '?focus=${Uri.encodeQueryComponent(star.messageId)}',
            ),
    );
  }
}
