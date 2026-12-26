import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/failure.dart';
import '../../../core/widgets/action_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/try_again.dart';
import '../../invites/presentation/invite_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../chat/presentation/hidden_actions.dart';
import '../../conversations/presentation/mute_actions.dart';
import '../../media/presentation/group_photo.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../../l10n/l10n.dart';

/// Group details: info, members and roles, permissions, leave.
class GroupInfoScreen extends ConsumerWidget {
  const GroupInfoScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conv = ref.watch(conversationProvider(conversationId));
    final members = ref.watch(conversationMembersProvider(conversationId));
    final me = ref.watch(currentUidProvider);
    return switch ((conv, members)) {
      (AsyncData(value: final c?), AsyncData(value: final m)) => _GroupInfoBody(
        conversation: c,
        members: m,
        me: me,
      ),
      (AsyncError(:final error), _) || (_, AsyncError(:final error))
          when AppFailure.from(error) is! PermissionFailure =>
        Scaffold(
          appBar: AppBar(),
          body: TryAgain(
            message: context.l10n.failure(error),
            onPressed: () {
              ref.invalidate(conversationProvider(conversationId));
              ref.invalidate(conversationMembersProvider(conversationId));
            },
          ),
        ),
      (AsyncError(), _) ||
      (_, AsyncError()) ||
      (AsyncData(value: null), _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.l10n.notMember)),
      ),
      _ => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

/// Runs a group action and reports failures in a snackbar. Returns true on success.
Future<bool> _run(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
    }
    return false;
  }
}

class _GroupInfoBody extends ConsumerWidget {
  const _GroupInfoBody({
    required this.conversation,
    required this.members,
    required this.me,
  });

  final Conversation conversation;
  final List<MemberState> members;
  final String me;

  static int _rank(GroupRole r) => switch (r) {
    GroupRole.owner => 0,
    GroupRole.admin => 1,
    GroupRole.member => 2,
    GroupRole.none => 3,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = conversation;
    final myState = members.where((m) => m.uid == me).firstOrNull;
    final myRole = myState?.groupRole ?? GroupRole.none;
    final perms = c.permissions;
    final repo = ref.read(conversationRepositoryProvider);
    final theme = Theme.of(context);
    final sorted = [...members]
      ..sort((a, b) {
        final byRole = _rank(a.groupRole).compareTo(_rank(b.groupRole));
        if (byRole != 0) return byRole;
        if (a.uid == me) return -1;
        if (b.uid == me) return 1;
        return a.uid.compareTo(b.uid);
      });

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.groupInfo),
        actions: [
          if (GroupPolicy.canEditInfo(perms, myRole))
            IconButton(
              key: const Key('editGroupInfo'),
              tooltip: context.l10n.editGroupInfo,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _EditInfoDialog(conversation: c),
              ),
            ),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 16),
          Center(
            child: _PhotoHeader(
              conversation: c,
              canEdit: GroupPolicy.canEditInfo(perms, myRole),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            c.name ?? context.l10n.groupFallback,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            '${context.l10n.groupFallback} · '
            '${context.l10n.membersCount(c.memberIds.length)}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          if ((c.description ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text(c.description!, textAlign: TextAlign.center),
            ),
          const SizedBox(height: 8),
          const Divider(),
          MuteTile(conversationId: c.id),
          ClearChatTile(conversationId: c.id),
          const Divider(),
          _SectionTitle(context.l10n.membersCount(c.memberIds.length)),
          if (GroupPolicy.canAddMembers(perms, myRole) &&
              c.memberIds.length < GroupPolicy.maxMembers)
            ListTile(
              key: const Key('addMembersTile'),
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.primary,
                child: Icon(
                  Icons.person_add_alt_1,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
              title: Text(context.l10n.addMembers),
              onTap: () => context.push('/conversation/${c.id}/add-members'),
            ),
          if (GroupPolicy.canAddMembers(perms, myRole))
            ListTile(
              key: const Key('inviteLinkTile'),
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.primary,
                child: Icon(Icons.link, color: theme.colorScheme.onPrimary),
              ),
              title: Text(context.l10n.inviteViaLink),
              onTap: () => context.push('/conversation/${c.id}/invite'),
            ),
          for (final m in sorted)
            _MemberTile(conversation: c, member: m, me: me, myRole: myRole),
          if (GroupPolicy.canEditPermissions(myRole)) ...[
            const Divider(),
            _SectionTitle(context.l10n.groupPermissions),
            _PermissionSwitch(
              title: context.l10n.permissionSend,
              value: perms.send == Audience.all,
              onChanged: (v) => _run(
                context,
                () => repo.updatePermissions(
                  c.id,
                  perms.copyWith(send: v ? Audience.all : Audience.admins),
                ),
              ),
            ),
            _PermissionSwitch(
              title: context.l10n.permissionAdd,
              value: perms.addMembers == Audience.all,
              onChanged: (v) => _run(
                context,
                () => repo.updatePermissions(
                  c.id,
                  perms.copyWith(
                    addMembers: v ? Audience.all : Audience.admins,
                  ),
                ),
              ),
            ),
            _PermissionSwitch(
              title: context.l10n.permissionEdit,
              value: perms.editInfo == Audience.all,
              onChanged: (v) => _run(
                context,
                () => repo.updatePermissions(
                  c.id,
                  perms.copyWith(editInfo: v ? Audience.all : Audience.admins),
                ),
              ),
            ),
          ],
          const Divider(),
          ListTile(
            key: const Key('leaveGroup'),
            leading: Icon(Icons.logout, color: theme.colorScheme.error),
            title: Text(
              context.l10n.leaveGroup,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            onTap: () => _leave(context, ref, myRole),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _leave(
    BuildContext context,
    WidgetRef ref,
    GroupRole myRole,
  ) async {
    if (!GroupPolicy.canLeave(myRole)) {
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(d.l10n.transferFirst),
          content: Text(
            conversation.memberIds.length > 1
                ? d.l10n.transferFirstBody
                : d.l10n.onlyMemberBody,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(d.l10n.ok),
            ),
          ],
        ),
      );
      return;
    }
    final ok = await confirmAction(
      context,
      title: context.l10n.leaveGroupTitle(conversation.name ?? 'group'),
      body: context.l10n.leaveGroupBody,
      action: context.l10n.leave,
    );
    if (!ok || !context.mounted) return;
    final repo = ref.read(conversationRepositoryProvider);
    if (await _run(
          context,
          () => repo.removeMember(conversation.id, me: me, uid: me),
        ) &&
        context.mounted) {
      context.go('/conversations');
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _PermissionSwitch extends StatelessWidget {
  const _PermissionSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(title),
    subtitle: Text(value ? context.l10n.everyone : context.l10n.adminsOnly),
    value: value,
    onChanged: onChanged,
  );
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({
    required this.conversation,
    required this.member,
    required this.me,
    required this.myRole,
  });

  final Conversation conversation;
  final MemberState member;
  final String me;
  final GroupRole myRole;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider(member.uid)).value;
    final name = ref.watch(displayNameProvider(member.uid));
    final isMe = member.uid == me;
    final role = member.groupRole;
    return ListTile(
      leading: UserAvatar(uid: member.uid, label: name),
      title: Text(isMe ? context.l10n.nameYou(name) : name),
      subtitle: profile == null ? null : Text('@${profile.username}'),
      trailing: role.isAdmin
          ? Chip(
              label: Text(
                role == GroupRole.owner
                    ? context.l10n.owner
                    : context.l10n.admin,
              ),
              visualDensity: VisualDensity.compact,
            )
          : null,
      onTap: isMe ? null : () => _actions(context, ref, name),
    );
  }

  void _actions(BuildContext context, WidgetRef ref, String name) {
    final repo = ref.read(conversationRepositoryProvider);
    final target = member.groupRole;
    final cid = conversation.id;
    final newCode = ref.read(inviteCodeGeneratorProvider);
    // Read again when it is used: another admin may have changed the link meanwhile.
    String? inviteCode() =>
        (ref.read(conversationProvider(cid)).value ?? conversation).inviteCode;
    showActionSheet<void>(
      context: context,
      children: (sheet) {
        void close() => Navigator.pop(sheet);
        return [
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: Text(sheet.l10n.messageName(name)),
            onTap: () async {
              close();
              String? id;
              final ok = await _run(context, () async {
                id = await repo.openDirect(me: me, other: member.uid);
              });
              if (ok && context.mounted) context.push('/conversation/$id');
            },
          ),
          if (GroupPolicy.canPromote(myRole, target))
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: Text(sheet.l10n.makeAdmin),
              onTap: () {
                close();
                _run(
                  context,
                  () => repo.setRole(
                    cid,
                    me: me,
                    uid: member.uid,
                    role: GroupRole.admin,
                  ),
                );
              },
            ),
          if (GroupPolicy.canDemote(myRole, target))
            ListTile(
              leading: const Icon(Icons.remove_moderator_outlined),
              title: Text(sheet.l10n.dismissAdmin),
              onTap: () {
                close();
                _run(
                  context,
                  () => repo.setRole(
                    cid,
                    me: me,
                    uid: member.uid,
                    role: GroupRole.member,
                  ),
                );
              },
            ),
          if (GroupPolicy.canTransferTo(myRole, target))
            ListTile(
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(sheet.l10n.makeOwner),
              onTap: () async {
                close();
                final ok = await confirmAction(
                  context,
                  title: context.l10n.makeOwnerTitle(name),
                  body: context.l10n.makeOwnerBody,
                  action: context.l10n.makeOwnerAction,
                );
                if (ok && context.mounted) {
                  await _run(
                    context,
                    () => repo.transferOwnership(cid, me: me, to: member.uid),
                  );
                }
              },
            ),
          if (GroupPolicy.canRemove(myRole, target))
            ListTile(
              leading: Icon(
                Icons.person_remove_outlined,
                color: Theme.of(sheet).colorScheme.error,
              ),
              title: Text(
                sheet.l10n.removeFromGroup,
                style: TextStyle(color: Theme.of(sheet).colorScheme.error),
              ),
              onTap: () async {
                close();
                final ok = await confirmAction(
                  context,
                  title: context.l10n.removeTitle(name),
                  body: inviteCode() == null
                      ? context.l10n.removeBody(name)
                      : context.l10n.removeBodyLink(name),
                  action: context.l10n.remove,
                );
                if (ok && context.mounted) {
                  final oldCode = inviteCode();
                  await _run(
                    context,
                    // Queued together, so neither waits for the other's answer.
                    () => Future.wait([
                      repo.removeMember(cid, me: me, uid: member.uid),
                      if (oldCode != null)
                        repo.setInviteCode(
                          cid,
                          me: me,
                          code: newCode(),
                          previous: oldCode,
                        ),
                    ]),
                  );
                }
              },
            ),
        ];
      },
    );
  }
}

class _EditInfoDialog extends ConsumerStatefulWidget {
  const _EditInfoDialog({required this.conversation});

  final Conversation conversation;

  @override
  ConsumerState<_EditInfoDialog> createState() => _EditInfoDialogState();
}

class _EditInfoDialogState extends ConsumerState<_EditInfoDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.conversation.name);
  late final _description = TextEditingController(
    text: widget.conversation.description,
  );
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await _run(
      context,
      () => ref
          .read(conversationRepositoryProvider)
          .updateGroupInfo(
            widget.conversation.id,
            me: ref.read(currentUidProvider),
            name: _name.text,
            description: _description.text,
            previousName: widget.conversation.name,
          ),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.editGroupInfo),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const Key('editGroupName'),
            controller: _name,
            maxLength: GroupPolicy.maxNameLength,
            decoration: InputDecoration(labelText: context.l10n.groupName),
            validator: context.l10n.groupNameProblem,
          ),
          TextFormField(
            controller: _description,
            maxLength: GroupPolicy.maxDescriptionLength,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: context.l10n.descriptionOptional,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(context.l10n.save),
      ),
    ],
  );
}

/// The group photo, with a camera button for whoever may edit the group info.
class _PhotoHeader extends ConsumerStatefulWidget {
  const _PhotoHeader({required this.conversation, required this.canEdit});

  final Conversation conversation;
  final bool canEdit;

  @override
  ConsumerState<_PhotoHeader> createState() => _PhotoHeaderState();
}

class _PhotoHeaderState extends ConsumerState<_PhotoHeader> {
  bool _busy = false;

  Future<void> _change() async {
    final c = widget.conversation;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('chooseGroupPhoto'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.l10n.choosePhoto),
              onTap: () => Navigator.pop(s, 'choose'),
            ),
            if (c.photoPath != null)
              ListTile(
                key: const Key('removeGroupPhoto'),
                leading: const Icon(Icons.delete_outline),
                title: Text(s.l10n.removePhoto),
                onTap: () => Navigator.pop(s, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    await _run(context, () async {
      if (choice == 'choose') {
        await changeGroupPhoto(ref, c.id);
      } else {
        await removeGroupPhoto(ref, c.id);
      }
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.conversation;
    final photo = GroupPhotoAvatar(
      label: c.name ?? context.l10n.groupFallback,
      photoPath: c.photoPath,
      radius: 48,
    );
    if (!widget.canEdit) return photo;
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        photo,
        if (_busy)
          const Positioned.fill(
            child: Center(child: CircularProgressIndicator()),
          ),
        Positioned(
          right: 0,
          bottom: 0,
          child: IconButton.filled(
            key: const Key('changeGroupPhoto'),
            tooltip: context.l10n.changeGroupPhoto,
            onPressed: _busy ? null : _change,
            style: IconButton.styleFrom(backgroundColor: scheme.primary),
            icon: Icon(
              Icons.photo_camera_outlined,
              size: 20,
              color: scheme.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
