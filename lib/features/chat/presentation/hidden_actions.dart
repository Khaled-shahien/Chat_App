import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import 'chat_providers.dart';

Future<bool> _confirm(
  BuildContext context,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirmHide'),
            onPressed: () => Navigator.pop(d, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Hides one message from my view only, after asking; also drops my star on it.
Future<void> deleteForMe(
  BuildContext context,
  WidgetRef ref, {
  required String conversationId,
  required String messageId,
}) async {
  final ok = await _confirm(
    context,
    'Delete for me?',
    'It disappears from this chat for you only. Others still see it.',
    'Delete for me',
  );
  if (!ok || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final me = ref.read(currentUidProvider);
  try {
    await ref
        .read(hiddenRepositoryProvider)
        .hide(me, conversationId, messageId);
    ref
        .read(starRepositoryProvider)
        .unstar(me, conversationId, messageId)
        .ignore();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeFailure(e))));
  }
}

/// "Clear chat" row for info screens: hides every message so far, for me only.
class ClearChatTile extends ConsumerWidget {
  const ClearChatTile({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    key: const Key('clearChat'),
    leading: const Icon(Icons.cleaning_services_outlined),
    title: const Text('Clear chat'),
    onTap: () async {
      final ok = await _confirm(
        context,
        'Clear this chat?',
        'All messages so far disappear for you only. Others still see them.',
        'Clear',
      );
      if (!ok || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref
            .read(hiddenRepositoryProvider)
            .clear(ref.read(currentUidProvider), conversationId);
        messenger.showSnackBar(const SnackBar(content: Text('Chat cleared.')));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(describeFailure(e))));
      }
    },
  );
}
