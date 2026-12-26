import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/try_again.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/read_receipts.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../domain/presence.dart';
import 'presence_providers.dart';
import '../../safety/presentation/safety_providers.dart';
import '../../../l10n/l10n.dart';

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
            .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(myPrivacyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.privacy)),
      body: switch (settings) {
        AsyncData(:final value) => ListView(
          children: [
            SwitchListTile(
              key: const Key('showOnline'),
              title: Text(context.l10n.showOnline),
              subtitle: Text(
                value.showOnline ? context.l10n.everyone : context.l10n.nobody,
              ),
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
              title: Text(context.l10n.showLastSeen),
              subtitle: Text(
                value.showLastSeen
                    ? context.l10n.everyone
                    : context.l10n.nobody,
              ),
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
              title: Text(context.l10n.blockedTitle),
              subtitle: Text(
                switch (ref.watch(blockedUidsProvider).value?.length ?? 0) {
                  0 => context.l10n.nobody,
                  final n => context.l10n.peopleCount(n),
                },
              ),
              onTap: () => context.push('/privacy/blocked'),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(context.l10n.privacyNote),
            ),
          ],
        ),
        AsyncError(:final error) => TryAgain(
          message: context.l10n.failure(error),
          onPressed: () => ref.invalidate(myPrivacyProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// Read receipts on / off; see [ReadReceiptsPolicy].
class _ReadReceiptsTile extends ConsumerWidget {
  const _ReadReceiptsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(readReceiptsEnabledProvider).value;
    return SwitchListTile(
      key: const Key('readReceipts'),
      title: Text(context.l10n.readReceipts),
      subtitle: Text(context.l10n.readReceiptsNote),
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(context.l10n.failure(e))),
                  );
                }
              }
            },
    );
  }
}
