import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/presentation/profile_providers.dart';
import '../domain/reactions.dart';

/// The first emoji in [raw] (one grapheme, so flags and ZWJ families stay whole), or null when
/// [raw] does not start with one: letters, digits and plain ASCII are refused.
String? normalizeEmoji(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  final first = t.characters.first;
  if (first.length > ReactionPolicy.maxLength) return null;
  if (RegExp(r'^[\x00-\x7F]+$').hasMatch(first)) return null;
  if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(first)) return null;
  return first;
}

/// Quick reactions at the top of the long-press menu; [current] (my reaction) is highlighted.
class ReactionBar extends StatelessWidget {
  const ReactionBar({
    super.key,
    required this.current,
    required this.onPick,
    required this.onMore,
  });

  final String? current;
  final ValueChanged<String> onPick;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // A custom emoji I chose that is not in the quick set still shows, highlighted.
    final extra = current != null && !ReactionPolicy.quick.contains(current)
        ? current
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final e in [...ReactionPolicy.quick, ?extra])
            Semantics(
              button: true,
              selected: e == current,
              label: e == current ? 'Remove reaction $e' : 'React with $e',
              child: InkResponse(
                key: Key('react_$e'),
                onTap: () => onPick(e),
                radius: 26,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: e == current
                      ? BoxDecoration(
                          color: scheme.primaryContainer,
                          shape: BoxShape.circle,
                        )
                      : null,
                  child: ExcludeSemantics(
                    child: Text(e, style: const TextStyle(fontSize: 26)),
                  ),
                ),
              ),
            ),
          IconButton(
            key: const Key('reactMore'),
            tooltip: 'More reactions',
            onPressed: onMore,
            icon: const Icon(Icons.add_reaction_outlined),
          ),
        ],
      ),
    );
  }
}

/// Asks for any emoji from the keyboard. Returns it, or null when cancelled.
Future<String?> pickAnyEmoji(BuildContext context) => showDialog<String>(
  context: context,
  builder: (_) => const _AnyEmojiDialog(),
);

class _AnyEmojiDialog extends StatefulWidget {
  const _AnyEmojiDialog();

  @override
  State<_AnyEmojiDialog> createState() => _AnyEmojiDialogState();
}

class _AnyEmojiDialogState extends State<_AnyEmojiDialog> {
  final _field = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit() {
    final e = normalizeEmoji(_field.text);
    if (e == null) {
      setState(() => _error = 'Type one emoji.');
      return;
    }
    Navigator.pop(context, e);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('React with any emoji'),
    content: TextField(
      key: const Key('anyEmoji'),
      controller: _field,
      autofocus: true,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 32),
      decoration: InputDecoration(
        hintText: 'Open the emoji keyboard',
        hintStyle: const TextStyle(fontSize: 14),
        errorText: _error,
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('anyEmojiOk'),
        onPressed: _submit,
        child: const Text('React'),
      ),
    ],
  );
}

/// Reaction counts under a bubble. Tapping opens who reacted.
class ReactionChips extends StatelessWidget {
  const ReactionChips({
    super.key,
    required this.groups,
    required this.mine,
    required this.onTap,
  });

  final List<ReactionGroup> groups;

  /// Under my bubble: aligned to the end.
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = groups.fold<int>(0, (n, g) => n + g.count);
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Semantics(
          button: true,
          label:
              '$total ${total == 1 ? 'reaction' : 'reactions'}: '
              '${groups.map((g) => '${g.emoji} ${g.count}').join(', ')}. '
              'Show who reacted',
          child: ExcludeSemantics(
            child: InkWell(
              key: const Key('reactionChips'),
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final g in groups)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: g.mine
                            ? scheme.primaryContainer
                            : scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: g.mine
                              ? scheme.primary
                              : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        g.count > 1 ? '${g.emoji} ${g.count}' : g.emoji,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Who reacted with what. My own row removes my reaction when tapped.
Future<void> showReactors(
  BuildContext context, {
  required List<ReactionGroup> groups,
  required String me,
  required VoidCallback? onRemoveMine,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (sheet) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        for (final g in groups)
          for (final uid in g.uids)
            _ReactorTile(
              uid: uid,
              emoji: g.emoji,
              isMe: uid == me,
              onRemove: uid == me && onRemoveMine != null
                  ? () {
                      Navigator.pop(sheet);
                      onRemoveMine();
                    }
                  : null,
            ),
      ],
    ),
  ),
);

class _ReactorTile extends ConsumerWidget {
  const _ReactorTile({
    required this.uid,
    required this.emoji,
    required this.isMe,
    this.onRemove,
  });

  final String uid;
  final String emoji;
  final bool isMe;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = isMe
        ? 'You'
        : ref.watch(profileProvider(uid)).value?.displayName ?? '…';
    return ListTile(
      key: Key('reactor_$uid'),
      title: Text(name),
      subtitle: onRemove != null ? const Text('Tap to remove') : null,
      trailing: Text(emoji, style: const TextStyle(fontSize: 24)),
      onTap: onRemove,
    );
  }
}
