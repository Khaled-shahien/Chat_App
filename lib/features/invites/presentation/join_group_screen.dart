import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/failure.dart';
import '../../../core/widgets/avatar.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../domain/invite.dart';
import 'invite_providers.dart';
import '../../../l10n/l10n.dart';

/// Opened from an invite link: shows the group and lets me join it.
class JoinGroupScreen extends ConsumerStatefulWidget {
  const JoinGroupScreen({super.key, required this.code});

  final String code;

  @override
  ConsumerState<JoinGroupScreen> createState() => _JoinGroupScreenState();
}

class _JoinGroupScreenState extends ConsumerState<JoinGroupScreen> {
  bool _busy = false;

  /// The chat on top of the chat list, so Back leads there (not out of the app).
  void _open(String conversationId) {
    final router = GoRouter.of(context);
    router.go('/conversations');
    router.push('/conversation/$conversationId');
  }

  Future<void> _join(InvitePreview p) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(conversationRepositoryProvider)
          .joinWithInvite(
            p.conversationId,
            me: ref.read(currentUidProvider),
            code: widget.code,
          );
      if (mounted) _open(p.conversationId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      // A refused join usually means the link was reset or turned off meanwhile.
      ref.invalidate(invitePreviewProvider(widget.code));
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = InviteLinks.isCode(widget.code);
    final preview = valid
        ? ref.watch(invitePreviewProvider(widget.code))
        : null;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.groupInvite)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: switch (preview) {
            null => Text(
              context.l10n.inviteNotValid,
              textAlign: TextAlign.center,
            ),
            AsyncData(:final value) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Photo(name: value.name, url: value.photoUrl),
                const SizedBox(height: 16),
                Text(
                  value.name,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.membersCount(value.memberCount),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                if (value.member)
                  FilledButton(
                    key: const Key('openJoinedGroup'),
                    onPressed: () => _open(value.conversationId),
                    child: Text(context.l10n.alreadyMemberOpen),
                  )
                else
                  FilledButton(
                    key: const Key('joinGroup'),
                    onPressed: _busy ? null : () => _join(value),
                    child: Text(
                      _busy ? context.l10n.joining : context.l10n.joinGroup,
                    ),
                  ),
              ],
            ),
            AsyncError(:final error) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.failure(error), textAlign: TextAlign.center),
                if (error is! InviteNotFoundFailure) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(invitePreviewProvider(widget.code)),
                    child: Text(context.l10n.tryAgain),
                  ),
                ],
              ],
            ),
            _ => const CircularProgressIndicator(),
          },
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.name, this.url});

  final String name;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final fallback = Avatar(label: name, radius: 48, group: true);
    final u = url;
    if (u == null) return fallback;
    return Semantics(
      label: context.l10n.photoOf(name),
      image: true,
      excludeSemantics: true,
      child: ClipOval(
        child: Image.network(
          u,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}
