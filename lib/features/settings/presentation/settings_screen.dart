import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/l10n.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/sign_out.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/app_settings.dart';
import 'settings_providers.dart';

/// Everything a person can set, in one place.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(myProfileProvider).value;
    final settings = ref.watch(appSettingsProvider);
    final preview = ref.watch(notificationPreviewProvider).value;
    void change(AppSettings next) =>
        ref.read(appSettingsProvider.notifier).change(next);

    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (me != null)
            ListTile(
              key: const Key('settingsProfile'),
              minTileHeight: 88,
              leading: UserAvatar.of(me, radius: 28),
              title: Text(
                me.displayName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              // A username is always written from left to right.
              subtitle: Text('\u2066@${me.username}\u2069'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile'),
            ),
          _Section(l.look),
          _Choice<ThemeMode>(
            key: const Key('settingsTheme'),
            icon: Icons.brightness_6_outlined,
            title: l.look,
            value: settings.theme,
            options: {
              ThemeMode.system: l.themeSystem,
              ThemeMode.light: l.themeLight,
              ThemeMode.dark: l.themeDark,
            },
            onChanged: (v) => change(settings.copyWith(theme: v)),
          ),
          _Choice<AppLanguage>(
            key: const Key('settingsLanguage'),
            icon: Icons.translate,
            title: l.language,
            value: settings.language,
            // Each language by its own name, so it is found in any language.
            options: {
              AppLanguage.system: l.languageSystem,
              AppLanguage.english: 'English',
              AppLanguage.arabic: 'العربية',
            },
            onChanged: (v) => change(settings.copyWith(language: v)),
          ),
          _Section(l.notifications),
          _Choice<NotificationPreview>(
            key: const Key('settingsPreview'),
            icon: Icons.notifications_outlined,
            title: l.notificationContent,
            note: l.notificationContentNote,
            value: preview,
            options: {
              NotificationPreview.full: l.previewFull,
              NotificationPreview.senderOnly: l.previewSenderOnly,
              NotificationPreview.generic: l.previewGeneric,
            },
            onChanged: (v) async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await ref
                    .read(notificationPreviewRepositoryProvider)
                    .set(ref.read(currentUidProvider), v);
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text(l.failure(e))));
              }
            },
          ),
          _Section(l.account),
          ListTile(
            key: const Key('settingsPrivacy'),
            leading: const Icon(Icons.lock_outline),
            title: Text(l.privacy),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/privacy'),
          ),
          ListTile(
            key: const Key('settingsSignOut'),
            leading: const Icon(Icons.logout),
            title: Text(l.signOut),
            onTap: () async {
              final ok = await confirmAction(
                context,
                title: l.signOutTitle,
                body: l.signOutBody,
                action: l.signOut,
                actionKey: const Key('confirmSignOut'),
              );
              if (ok && context.mounted) await signOut(ref);
            },
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

/// A setting with a few answers: shows the current one, and opens the list on tap.
class _Choice<T extends Object> extends StatelessWidget {
  const _Choice({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.note,
  });

  final IconData icon;
  final String title;
  final String? note;

  /// Null until it is known.
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  Future<void> _open(BuildContext context) async {
    final picked = await showDialog<T>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        scrollable: true,
        content: RadioGroup<T>(
          groupValue: value,
          onChanged: (v) => Navigator.pop(dialog, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final MapEntry(:key, value: label) in options.entries)
                RadioListTile<T>(
                  key: ValueKey(key),
                  value: key,
                  title: Text(label),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              if (note case final note?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Text(
                    note,
                    style: Theme.of(dialog).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(dialog.l10n.cancel),
          ),
        ],
      ),
    );
    if (picked != null && picked != value) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(options[value] ?? '…'),
    enabled: value != null,
    onTap: () => _open(context),
  );
}
