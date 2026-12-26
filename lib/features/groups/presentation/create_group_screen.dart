import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/failure.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/domain/profile.dart';
import 'user_picker.dart';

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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not add: $names')));
      }
      context.pushReplacement('/conversation/${result.id}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(describeFailure(e))));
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
          title: 'Leave without creating the group?',
          body: 'The name and the people you chose are not saved.',
          action: 'Leave',
        );
        if (leave) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('New group'),
          actions: [
            TextButton(
              key: const Key('createGroup'),
              onPressed: _busy ? null : _create,
              child: const Text('Create'),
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
                  decoration: const InputDecoration(
                    labelText: 'Group name',
                    prefixIcon: Icon(Icons.group_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: GroupPolicy.validateName,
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
                  'Add members (${_selected.length})',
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
