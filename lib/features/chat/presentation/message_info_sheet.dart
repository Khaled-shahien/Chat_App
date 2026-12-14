import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../conversations/domain/conversation.dart';
import '../../conversations/domain/read_receipts.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/message.dart';
import '../domain/message_info.dart';

/// Read by / delivered to / waiting for one of my messages.
Future<void> showMessageInfo(
  BuildContext context, {
  required Message message,
  required String conversationId,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) =>
      MessageInfoSheet(message: message, conversationId: conversationId),
);

class MessageInfoSheet extends ConsumerWidget {
  const MessageInfoSheet({
    super.key,
    required this.message,
    required this.conversationId,
  });

  final Message message;
  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    final members =
        ref.watch(conversationMembersProvider(conversationId)).value ??
        const [];
    final groups = MessageInfo.byReceipt(
      message,
      ReadReceiptsPolicy.visible(
        members.where((m) => m.uid != me),
        enabled: ref.watch(readReceiptsEnabledProvider).value ?? true,
        isGroup: !Conversation.isDirectId(conversationId),
      ),
    );
    final theme = Theme.of(context);
    Widget section(Receipt r, String title, IconData icon, Color? color) {
      final people = groups[r]!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            key: Key('info_${r.name}'),
            leading: Icon(icon, color: color),
            title: Text(title, style: theme.textTheme.titleSmall),
            trailing: Text('${people.length}'),
          ),
          for (final p in people)
            ListTile(
              key: Key('info_${r.name}_${p.uid}'),
              contentPadding: const EdgeInsets.only(left: 72, right: 16),
              leading: UserAvatar(
                uid: p.uid,
                label: ref.watch(displayNameProvider(p.uid)),
              ),
              title: Text(ref.watch(displayNameProvider(p.uid))),
            ),
        ],
      );
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Message info', style: theme.textTheme.titleLarge),
            ),
            section(
              Receipt.read,
              'Read by',
              Icons.done_all,
              theme.colorScheme.primary,
            ),
            section(Receipt.delivered, 'Delivered to', Icons.done_all, null),
            section(Receipt.waiting, 'Not delivered yet', Icons.check, null),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Text(
                'Delivered means it reached their app while the app was open.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
