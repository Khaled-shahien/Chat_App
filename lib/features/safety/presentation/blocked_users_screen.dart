import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../../core/widgets/try_again.dart';
import '../../../core/widgets/avatar.dart';
import '../../profile/presentation/profile_providers.dart';
import 'safety_actions.dart';
import 'safety_providers.dart';

class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedUidsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked')),
      body: switch (blocked) {
        AsyncData(:final value) when value.isEmpty => const Center(
          child: Text('You have not blocked anyone.'),
        ),
        AsyncData(:final value) => ListView(
          children: [
            for (final uid in value)
              Builder(
                builder: (context) {
                  final p = ref.watch(profileProvider(uid)).value;
                  final name = ref.watch(displayNameProvider(uid));
                  return ListTile(
                    leading: Avatar(label: name),
                    title: Text(name),
                    subtitle: p == null ? null : Text('@${p.username}'),
                    trailing: TextButton(
                      key: Key('unblock_$uid'),
                      onPressed: () =>
                          unblock(context, ref, uid: uid, name: name),
                      child: const Text('Unblock'),
                    ),
                  );
                },
              ),
          ],
        ),
        AsyncError(:final error) => TryAgain(
          message: describeFailure(error),
          onPressed: () => ref.invalidate(blockedUidsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
