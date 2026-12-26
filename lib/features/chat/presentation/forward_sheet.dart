import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/try_again.dart';
import '../../media/presentation/group_photo.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../safety/presentation/safety_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../domain/forwarding.dart';
import '../../../l10n/l10n.dart';

/// Lets the user pick up to [ForwardPolicy.maxTargets] chats to forward a message to. Returns
/// the chosen conversation ids, or null when dismissed.
Future<List<String>?> pickForwardTargets(BuildContext context) =>
    showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const ForwardSheet(),
    );

class ForwardSheet extends ConsumerStatefulWidget {
  const ForwardSheet({super.key});

  @override
  ConsumerState<ForwardSheet> createState() => _ForwardSheetState();
}

class _ForwardSheetState extends ConsumerState<ForwardSheet> {
  final _selected = <String>[];

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id) && _selected.length < ForwardPolicy.maxTargets) {
      _selected.add(id);
    }
  });

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUidProvider);
    final blocked = ref.watch(blockedUidsProvider).value ?? const <String>{};
    final list = ref.watch(conversationListProvider);
    final full = _selected.length >= ForwardPolicy.maxTargets;
    final theme = Theme.of(context);

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Text(
                context.l10n.forwardTo,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                full
                    ? context.l10n.forwardLimitReached(ForwardPolicy.maxTargets)
                    : context.l10n.forwardLimit(ForwardPolicy.maxTargets),
                key: const Key('forwardHint'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: full
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: switch (list) {
                AsyncData(:final value) => () {
                  final targets = [
                    for (final item in value)
                      if (ForwardPolicy.canPostIn(
                        item,
                        me: me,
                        blocked: blocked,
                      ))
                        item,
                  ];
                  if (targets.isEmpty) {
                    return Center(child: Text(context.l10n.noForwardTargets));
                  }
                  return ListView.builder(
                    itemCount: targets.length,
                    itemBuilder: (_, i) {
                      final id = targets[i].conversation.id;
                      final selected = _selected.contains(id);
                      return _TargetTile(
                        item: targets[i],
                        selected: selected,
                        enabled: selected || !full,
                        onTap: () => _toggle(id),
                      );
                    },
                  );
                }(),
                AsyncError() => TryAgain(
                  message: context.l10n.chatsNotLoaded,
                  onPressed: () {
                    ref.invalidate(myConversationsProvider);
                    ref.invalidate(myMemberStatesProvider);
                  },
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: FilledButton.icon(
                key: const Key('forwardSend'),
                onPressed: _selected.isEmpty
                    ? null
                    : () => Navigator.pop(context, List.of(_selected)),
                icon: const Icon(Icons.send),
                label: Text(
                  _selected.isEmpty
                      ? context.l10n.send
                      : context.l10n.sendToCount(_selected.length),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetTile extends ConsumerWidget {
  const _TargetTile({
    required this.item,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final ConversationListItem item;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = item.conversation;
    final me = ref.watch(currentUidProvider);
    final title = c.isGroup
        ? (c.name ?? context.l10n.groupFallback)
        : ref.watch(displayNameProvider(c.otherMember(me)));
    return CheckboxListTile(
      key: Key('forwardTarget_${c.id}'),
      value: selected,
      enabled: enabled,
      onChanged: (_) => onTap(),
      secondary: c.isGroup
          ? GroupPhotoAvatar(label: title, photoPath: c.photoPath)
          : UserAvatar(uid: c.otherMember(me), label: title),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: c.isGroup ? Text(context.l10n.groupFallback) : null,
    );
  }
}
