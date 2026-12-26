import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/failure.dart';
import '../../../core/widgets/try_again.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/read_receipts.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../domain/presence.dart';
import 'presence_providers.dart';
import '../../safety/presentation/safety_providers.dart';

/// Who can see when I'm online and when I was last seen. Enforced by the database rules:
/// with "nobody", other users' reads of that node are denied.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    PrivacySettings next,
  ) async {
    try {
      await ref
          .read(presenceRepositoryProvider)
          .setPrivacy(ref.read(currentUidProvider), next);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(describeFailure(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(myPrivacyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: switch (settings) {
        AsyncData(:final value) => ListView(
          children: [
            SwitchListTile(
              key: const Key('showOnline'),
              title: const Text('Show when I\'m online'),
              subtitle: Text(value.showOnline ? 'Everyone' : 'Nobody'),
              value: value.showOnline,
              onChanged: (v) => _save(
                context,
                ref,
                PrivacySettings(
                  showOnline: v,
                  showLastSeen: value.showLastSeen,
                ),
              ),
            ),
            SwitchListTile(
              key: const Key('showLastSeen'),
              title: const Text('Show my last seen'),
              subtitle: Text(value.showLastSeen ? 'Everyone' : 'Nobody'),
              value: value.showLastSeen,
              onChanged: (v) => _save(
                context,
                ref,
                PrivacySettings(showOnline: value.showOnline, showLastSeen: v),
              ),
            ),
            const _ReadReceiptsTile(),
            const Divider(),
            ListTile(
              key: const Key('blockedUsers'),
              leading: const Icon(Icons.block),
              title: const Text('Blocked'),
              subtitle: Text(
                _blockedCount(
                  ref.watch(blockedUidsProvider).value?.length ?? 0,
                ),
              ),
              onTap: () => context.push('/privacy/blocked'),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'When hidden, other people cannot read this at all; the server rules refuse it. '
                'Typing indicators are shown only to members of the same chat.',
              ),
            ),
          ],
        ),
        AsyncError(:final error) => TryAgain(
          message: describeFailure(error),
          onPressed: () => ref.invalidate(myPrivacyProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

String _blockedCount(int n) => switch (n) {
  0 => 'Nobody',
  1 => '1 person',
  _ => '$n people',
};

/// Read receipts on / off; see [ReadReceiptsPolicy].
class _ReadReceiptsTile extends ConsumerWidget {
  const _ReadReceiptsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(readReceiptsEnabledProvider).value;
    return SwitchListTile(
      key: const Key('readReceipts'),
      title: const Text('Read receipts'),
      subtitle: const Text(
        'If turned off, people in direct chats won\'t see when you read their messages, '
        'and you won\'t see when they read yours. Group chats always send read receipts.',
      ),
      value: enabled ?? true,
      onChanged: enabled == null
          ? null
          : (v) async {
              try {
                await ref
                    .read(readReceiptsRepositoryProvider)
                    .setEnabled(ref.read(currentUidProvider), v);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(describeFailure(e))));
                }
              }
            },
    );
  }
}
