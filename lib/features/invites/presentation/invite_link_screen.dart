import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../domain/invite.dart';
import 'invite_providers.dart';

/// A group's invite link: create, copy, reset or turn off. For whoever may add members.
class InviteLinkScreen extends ConsumerStatefulWidget {
  const InviteLinkScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<InviteLinkScreen> createState() => _InviteLinkScreenState();
}

class _InviteLinkScreenState extends ConsumerState<InviteLinkScreen> {
  bool _busy = false;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _set(Conversation c, {required bool on}) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(conversationRepositoryProvider)
          .setInviteCode(
            c.id,
            me: ref.read(currentUidProvider),
            code: on ? ref.read(inviteCodeGeneratorProvider)() : null,
            previous: c.inviteCode,
          );
    } catch (e) {
      if (mounted) _say(describeFailure(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final conv = ref.watch(conversationProvider(widget.conversationId)).value;
    final me = ref.watch(currentUidProvider);
    final myRole =
        ref
            .watch(conversationMembersProvider(widget.conversationId))
            .value
            ?.where((m) => m.uid == me)
            .firstOrNull
            ?.groupRole ??
        GroupRole.none;
    final canManage =
        conv != null && GroupPolicy.canAddMembers(conv.permissions, myRole);
    final code = conv?.inviteCode;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invite via link'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: conv == null
          ? const Center(child: CircularProgressIndicator())
          : !canManage
          ? const Center(
              child: Text(
                'Only people who may add members can share the link.',
              ),
            )
          : ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Anyone signed in to Chat who has this link can join this group. Share it '
                    'only with people you trust.',
                  ),
                ),
                if (code == null)
                  ListTile(
                    key: const Key('createInviteLink'),
                    leading: const Icon(Icons.add_link),
                    title: const Text('Create invite link'),
                    enabled: !_busy,
                    onTap: () => _set(conv, on: true),
                  )
                else ...[
                  ListTile(
                    leading: const Icon(Icons.link),
                    title: SelectableText(
                      InviteLinks.linkFor(code),
                      key: const Key('inviteLinkText'),
                    ),
                  ),
                  Builder(
                    builder: (tile) => ListTile(
                      key: const Key('shareInviteLink'),
                      leading: const Icon(Icons.share),
                      title: const Text('Share link'),
                      onTap: () async {
                        final box = tile.findRenderObject() as RenderBox?;
                        try {
                          await ref.read(shareTextProvider)(
                            'Join "${conv.name ?? 'our group'}" on Chat: ${InviteLinks.linkFor(code)}',
                            subject: 'Group invite',
                            origin: box == null
                                ? null
                                : box.localToGlobal(Offset.zero) & box.size,
                          );
                        } catch (e) {
                          if (mounted) _say(describeFailure(e));
                        }
                      },
                    ),
                  ),
                  ListTile(
                    key: const Key('copyInviteLink'),
                    leading: const Icon(Icons.copy),
                    title: const Text('Copy link'),
                    onTap: () async {
                      await Clipboard.setData(
                        ClipboardData(text: InviteLinks.linkFor(code)),
                      );
                      if (mounted) _say('Link copied');
                    },
                  ),
                  ListTile(
                    key: const Key('resetInviteLink'),
                    leading: const Icon(Icons.refresh),
                    title: const Text('Reset link'),
                    subtitle: const Text('The current link stops working.'),
                    enabled: !_busy,
                    onTap: () async {
                      if (await _confirm(
                        'Reset invite link?',
                        'People will no longer be able to join with the current link.',
                        'Reset',
                      )) {
                        await _set(conv, on: true);
                      }
                    },
                  ),
                  ListTile(
                    key: const Key('turnOffInviteLink'),
                    leading: const Icon(Icons.link_off),
                    title: const Text('Turn off link'),
                    enabled: !_busy,
                    onTap: () async {
                      if (await _confirm(
                        'Turn off invite link?',
                        'Nobody will be able to join with it.',
                        'Turn off',
                      )) {
                        await _set(conv, on: false);
                      }
                    },
                  ),
                ],
              ],
            ),
    );
  }
}
