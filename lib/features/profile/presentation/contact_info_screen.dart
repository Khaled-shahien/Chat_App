import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../chat/presentation/hidden_actions.dart';
import '../../conversations/presentation/mute_actions.dart';
import '../../safety/presentation/safety_actions.dart';
import '../../safety/presentation/safety_providers.dart';
import '../domain/profile.dart';
import 'profile_photo.dart';
import 'profile_providers.dart';
import '../../../l10n/l10n.dart';

/// The other person of a direct chat: photo, name, username, bio, and block / report.
class ContactInfoScreen extends ConsumerWidget {
  const ContactInfoScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUidProvider);
    final conv = ref.watch(conversationProvider(conversationId)).value;
    final otherId = conv == null || conv.isGroup ? null : conv.otherMember(me);
    final profileAsync = otherId == null
        ? null
        : ref.watch(profileProvider(otherId));
    final profile = profileAsync?.value;
    final deleted = profileAsync is AsyncData<Profile?> && profile == null;
    final iBlocked =
        otherId != null &&
        (ref.watch(blockedUidsProvider).value?.contains(otherId) ?? false);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.contactInfo)),
      body: deleted
          ? Center(
              key: const Key('contactDeleted'),
              child: Text(context.l10n.accountDeleted),
            )
          : otherId == null || profile == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              children: [
                Center(
                  child: UserAvatar(
                    uid: otherId,
                    label: profile.displayName,
                    radius: 56,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  profile.displayName,
                  key: const Key('contactName'),
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                Text(
                  usernameTag(profile.username),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (profile.bio != null)
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(context.l10n.about),
                    subtitle: Text(profile.bio!, key: const Key('contactBio')),
                  ),
                MuteTile(conversationId: conversationId),
                ClearChatTile(conversationId: conversationId),
                const Divider(),
                ListTile(
                  key: const Key('contactBlock'),
                  leading: Icon(Icons.block, color: theme.colorScheme.error),
                  title: Text(
                    iBlocked
                        ? context.l10n.unblockName(profile.displayName)
                        : context.l10n.blockName(profile.displayName),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  onTap: () => iBlocked
                      ? unblock(
                          context,
                          ref,
                          uid: otherId,
                          name: profile.displayName,
                        )
                      : confirmAndBlock(
                          context,
                          ref,
                          uid: otherId,
                          name: profile.displayName,
                        ),
                ),
                ListTile(
                  key: const Key('contactReport'),
                  leading: Icon(
                    Icons.flag_outlined,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    context.l10n.reportName(profile.displayName),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  onTap: () => showReportSheet(
                    context,
                    ref,
                    targetUid: otherId,
                    targetName: profile.displayName,
                    conversationId: conversationId,
                  ),
                ),
              ],
            ),
    );
  }
}
