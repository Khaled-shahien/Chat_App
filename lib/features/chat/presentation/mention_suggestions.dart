import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/l10n.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/mentions.dart';

/// The members whose name fits what is typed after an "@", above the composer. Takes no room
/// when nobody fits.
class MentionSuggestions extends ConsumerWidget {
  const MentionSuggestions({
    super.key,
    required this.query,
    required this.uids,
    required this.onPick,
  });

  final String query;

  /// Who to offer, the likeliest first. Every one is a profile to load, so until two letters
  /// are typed only the first [atFirst] are.
  final List<String> uids;
  static const atFirst = 20;
  final void Function(String uid, String name) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people =
        [
              for (final uid in query.length < 2 ? uids.take(atFirst) : uids)
                ?ref.watch(profileProvider(uid)).value,
            ]
            .where(
              (p) => MentionPolicy.matches(
                query,
                name: p.displayName,
                username: p.username,
              ),
            )
            .toList();
    if (people.isEmpty) return const SizedBox.shrink();
    return Semantics(
      container: true,
      label: context.l10n.mentionPeople,
      child: Container(
        key: const Key('mentionSuggestions'),
        constraints: const BoxConstraints(maxHeight: 200),
        margin: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: people.length,
            itemBuilder: (_, i) {
              final p = people[i];
              return ListTile(
                key: Key('mention_${p.uid}'),
                dense: true,
                minTileHeight: 48,
                leading: UserAvatar.of(p, radius: 16),
                title: Text(p.displayName),
                subtitle: Text(usernameTag(p.username)),
                onTap: () => onPick(p.uid, p.displayName),
              );
            },
          ),
        ),
      ),
    );
  }
}
