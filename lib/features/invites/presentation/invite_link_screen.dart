import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../domain/invite.dart';
import 'invite_providers.dart';
import '../../../l10n/l10n.dart';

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
      if (mounted) _say(context.l10n.failure(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _confirm(String title, String body, String action) =>
      confirmAction(context, title: title, body: body, action: action);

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
        title: Text(context.l10n.inviteViaLink),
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
          ? Center(child: Text(context.l10n.inviteNotAllowed))
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(context.l10n.inviteWarning),
                ),
                if (code == null)
                  ListTile(
                    key: const Key('createInviteLink'),
                    leading: const Icon(Icons.add_link),
                    title: Text(context.l10n.createInviteLink),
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
                      title: Text(context.l10n.shareLink),
                      onTap: () async {
                        final box = tile.findRenderObject() as RenderBox?;
                        final l = context.l10n;
                        try {
                          await ref.read(shareTextProvider)(
                            context.l10n.inviteMessage(
                              conv.name ?? context.l10n.groupFallback,
                              InviteLinks.linkFor(code),
                            ),
                            subject: context.l10n.groupInvite,
                            origin: box == null
                                ? null
                                : box.localToGlobal(Offset.zero) & box.size,
                          );
                        } catch (e) {
                          if (mounted) _say(l.failure(e));
                        }
                      },
                    ),
                  ),
                  ListTile(
                    key: const Key('copyInviteLink'),
                    leading: const Icon(Icons.copy),
                    title: Text(context.l10n.copyLink),
                    onTap: () async {
                      final copied = context.l10n.linkCopied;
                      await Clipboard.setData(
                        ClipboardData(text: InviteLinks.linkFor(code)),
                      );
                      if (mounted) _say(copied);
                    },
                  ),
                  ListTile(
                    key: const Key('resetInviteLink'),
                    leading: const Icon(Icons.refresh),
                    title: Text(context.l10n.resetLink),
                    subtitle: Text(context.l10n.resetLinkNote),
                    enabled: !_busy,
                    onTap: () async {
                      if (await _confirm(
                        context.l10n.resetLinkTitle,
                        context.l10n.resetLinkBody,
                        context.l10n.reset,
                      )) {
                        await _set(conv, on: true);
                      }
                    },
                  ),
                  ListTile(
                    key: const Key('turnOffInviteLink'),
                    leading: const Icon(Icons.link_off),
                    title: Text(context.l10n.turnOffLink),
                    enabled: !_busy,
                    onTap: () async {
                      if (await _confirm(
                        context.l10n.turnOffLinkTitle,
                        context.l10n.turnOffLinkBody,
                        context.l10n.turnOff,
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
