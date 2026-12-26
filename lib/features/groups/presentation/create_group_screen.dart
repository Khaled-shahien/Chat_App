import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/domain/profile.dart';
import 'user_picker.dart';
import '../../../l10n/l10n.dart';

/// Name the group and pick its first members.
class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  Map<String, Profile> _selected = {};
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(conversationRepositoryProvider)
          .createGroup(
            me: ref.read(currentUidProvider),
            name: _name.text,
            memberIds: _selected.keys.toList(),
          );
      if (!mounted) return;
      if (result.failed.isNotEmpty) {
        final names = result.failed
            .map((u) => _selected[u]?.displayName ?? u)
            .join(', ');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.couldNotAdd(names))),
        );
      }
      context.pushReplacement('/conversation/${result.id}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _name.text.trim().isEmpty && _selected.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final leave = await confirmAction(
          context,
          title: context.l10n.leaveCreateTitle,
          body: context.l10n.leaveCreateBody,
          action: context.l10n.leave,
        );
        if (leave) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.newGroup),
          actions: [
            TextButton(
              key: const Key('createGroup'),
              onPressed: _busy ? null : _create,
              child: Text(context.l10n.create),
            ),
          ],
          bottom: _busy
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(2),
                  child: LinearProgressIndicator(),
                )
              : null,
        ),
        body: Column(
          children: [
            Form(
              key: _form,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: TextFormField(
                  key: const Key('groupName'),
                  controller: _name,
                  autofocus: true,
                  maxLength: GroupPolicy.maxNameLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: context.l10n.groupName,
                    prefixIcon: const Icon(Icons.group_outlined),
                    border: const OutlineInputBorder(),
                  ),
                  validator: context.l10n.groupNameProblem,
                  // Rebuilds, so that Back knows there is something to lose.
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  context.l10n.addMembersCount(_selected.length),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
            Expanded(
              child: UserPicker(
                selected: _selected,
                maxSelected: GroupPolicy.maxMembers - 1,
                onChanged: (s) => setState(() => _selected = s),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
