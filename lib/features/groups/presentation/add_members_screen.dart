import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/domain/profile.dart';
import 'user_picker.dart';
import '../../../l10n/l10n.dart';

class AddMembersScreen extends ConsumerStatefulWidget {
  const AddMembersScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<AddMembersScreen> createState() => _AddMembersScreenState();
}

class _AddMembersScreenState extends ConsumerState<AddMembersScreen> {
  Map<String, Profile> _selected = {};
  bool _busy = false;

  Future<void> _add() async {
    setState(() => _busy = true);
    final repo = ref.read(conversationRepositoryProvider);
    final me = ref.read(currentUidProvider);
    final failed = <String>[];
    for (final p in _selected.values) {
      try {
        await repo.addMember(widget.conversationId, me: me, uid: p.uid);
      } on AppFailure {
        failed.add(p.displayName);
      }
    }
    if (!mounted) return;
    if (failed.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotAdd(failed.join(', ')))),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final members =
        ref
            .watch(conversationProvider(widget.conversationId))
            .value
            ?.memberIds ??
        [];
    final room = GroupPolicy.maxMembers - members.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.addMembers),
        actions: [
          TextButton(
            key: const Key('addMembers'),
            onPressed: _busy || _selected.isEmpty ? null : _add,
            child: Text(
              _selected.isEmpty
                  ? context.l10n.add
                  : context.l10n.addCount(_selected.length),
            ),
          ),
        ],
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: UserPicker(
        selected: _selected,
        exclude: members.toSet(),
        maxSelected: room < 0 ? 0 : room,
        onChanged: (s) => setState(() => _selected = s),
      ),
    );
  }
}
