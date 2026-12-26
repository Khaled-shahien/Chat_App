import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/try_again.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/starred.dart';
import 'chat_providers.dart';
import '../../../l10n/l10n.dart';

/// Every message I starred, newest star first. Tapping one opens its chat at that message.
class StarredScreen extends ConsumerWidget {
  const StarredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stars = ref.watch(myStarsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.starredMessages)),
      body: switch (stars) {
        AsyncData(:final value) when value.isEmpty => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              context.l10n.noStarred,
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
          message: context.l10n.failure(error),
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
        ? (conv.name ?? context.l10n.groupFallback)
        : ref.watch(displayNameProvider(conv.otherMember(me)));
    final sender = m == null
        ? ''
        : m.senderId == me
        ? context.l10n.you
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
            ? context.l10n.messageUnavailable
            : m == null
            ? '…'
            : context.l10n.summary(m),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: unavailable
            ? TextStyle(
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m?.createdAt != null)
            Text(
              context.l10n.listTime(m!.createdAt),
              style: theme.textTheme.labelSmall,
            ),
          IconButton(
            key: Key('unstar_${star.messageId}'),
            tooltip: context.l10n.unstar,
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
