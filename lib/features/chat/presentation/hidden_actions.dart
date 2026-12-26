import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import 'chat_providers.dart';
import '../../../l10n/l10n.dart';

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
            child: Text(d.l10n.cancel),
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
    context.l10n.deleteForMeTitle,
    context.l10n.deleteForMeBody,
    context.l10n.deleteForMe,
  );
  if (!ok || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final l = context.l10n;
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
    messenger.showSnackBar(SnackBar(content: Text(l.failure(e))));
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
    title: Text(context.l10n.clearChat),
    onTap: () async {
      final ok = await _confirm(
        context,
        context.l10n.clearChatTitle,
        context.l10n.clearChatBody,
        context.l10n.clear,
      );
      if (!ok || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final l = context.l10n;
      try {
        await ref
            .read(hiddenRepositoryProvider)
            .clear(ref.read(currentUidProvider), conversationId);
        messenger.showSnackBar(SnackBar(content: Text(l.chatCleared)));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(l.failure(e))));
      }
    },
  );
}
