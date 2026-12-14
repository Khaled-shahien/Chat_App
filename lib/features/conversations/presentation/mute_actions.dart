import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/mute.dart';
import 'conversation_providers.dart';

/// Asks how long to mute, then mutes. Mentions still notify (see `notify`).
Future<void> pickMute(
  BuildContext context,
  WidgetRef ref,
  String conversationId,
) async {
  final choice = await showModalBottomSheet<MuteDuration>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text('Mute notifications'),
            subtitle: Text(
              'You will still be notified when someone mentions you.',
            ),
          ),
          for (final d in MuteDuration.values)
            ListTile(
              key: Key('mute_${d.name}'),
              leading: const Icon(Icons.notifications_off_outlined),
              title: Text(MutePolicy.option(d)),
              onTap: () => Navigator.pop(sheet, d),
            ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  await _write(
    context,
    ref,
    conversationId,
    MutePolicy.until(choice, DateTime.now()),
  );
}

Future<void> unmute(
  BuildContext context,
  WidgetRef ref,
  String conversationId,
) => _write(context, ref, conversationId, null);

Future<void> _write(
  BuildContext context,
  WidgetRef ref,
  String conversationId,
  DateTime? until,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(conversationRepositoryProvider).updateMyState(
      conversationId,
      ref.read(currentUidProvider),
      {'mutedUntil': until},
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeFailure(e))));
  }
}

/// "Mute notifications" / "Muted until …" row for info screens.
class MuteTile extends ConsumerWidget {
  const MuteTile({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final until = ref
        .watch(myMemberStatesProvider)
        .value?[conversationId]
        ?.mutedUntil;
    final now = DateTime.now();
    final muted = until != null && until.isAfter(now);
    return ListTile(
      key: const Key('muteTile'),
      leading: Icon(
        muted ? Icons.notifications_off : Icons.notifications_outlined,
      ),
      title: Text(muted ? MutePolicy.label(until, now) : 'Mute notifications'),
      subtitle: muted ? const Text('Tap to unmute') : null,
      onTap: () => muted
          ? unmute(context, ref, conversationId)
          : pickMute(context, ref, conversationId),
    );
  }
}
