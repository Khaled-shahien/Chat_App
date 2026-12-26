import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/try_again.dart';
import '../../media/presentation/group_photo.dart';
import '../domain/profile.dart';
import 'profile_photo.dart';
import 'profile_providers.dart';
import '../../../l10n/l10n.dart';

/// My profile: photo (choose or remove), display name and username.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Profile p, {
    required bool bio,
  }) async {
    final text = await showDialog<String>(
      context: context,
      builder: (dialog) => _EditDialog(
        title: bio ? dialog.l10n.about : dialog.l10n.yourName,
        initial: bio ? (p.bio ?? '') : p.displayName,
        maxLength: bio ? ProfilePolicy.maxBio : ProfilePolicy.maxName,
        validate: bio ? dialog.l10n.bioProblem : dialog.l10n.personNameProblem,
        multiline: bio,
      ),
    );
    if (text == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateDetails(
            p.uid,
            displayName: bio ? p.displayName : text,
            bio: bio ? text : (p.bio ?? ''),
          );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.failure(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.profile)),
      body: switch (me) {
        AsyncData(:final value?) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            Center(child: _PhotoHeader(profile: value)),
            const SizedBox(height: 24),
            ListTile(
              key: const Key('editName'),
              leading: const Icon(Icons.person_outline),
              title: Text(context.l10n.name),
              subtitle: Text(value.displayName),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _edit(context, ref, value, bio: false),
            ),
            ListTile(
              key: const Key('editBio'),
              leading: const Icon(Icons.info_outline),
              title: Text(context.l10n.about),
              subtitle: Text(
                value.bio ?? context.l10n.aboutHint,
                style: value.bio == null
                    ? TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      )
                    : null,
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _edit(context, ref, value, bio: true),
            ),
            ListTile(
              leading: const Icon(Icons.alternate_email),
              title: Text(context.l10n.username),
              subtitle: Text(usernameTag(value.username)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(context.l10n.photoVisibility),
            ),
          ],
        ),
        AsyncError(:final error) => TryAgain(
          message: context.l10n.failure(error),
          onPressed: () => ref.invalidate(profileOfUidProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _PhotoHeader extends ConsumerStatefulWidget {
  const _PhotoHeader({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_PhotoHeader> createState() => _PhotoHeaderState();
}

class _PhotoHeaderState extends ConsumerState<_PhotoHeader> {
  bool _busy = false;

  Future<void> _change() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('chooseProfilePhoto'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.l10n.choosePhoto),
              onTap: () => Navigator.pop(s, 'choose'),
            ),
            if (widget.profile.photoPath != null)
              ListTile(
                key: const Key('removeProfilePhoto'),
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
    try {
      if (choice == 'choose') {
        await changeProfilePhoto(ref);
      } else {
        await removeProfilePhoto(ref);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        PhotoAvatar(label: p.displayName, photoPath: p.photoPath, radius: 56),
        if (_busy)
          const Positioned.fill(
            child: Center(child: CircularProgressIndicator()),
          ),
        Positioned(
          right: 0,
          bottom: 0,
          child: IconButton.filled(
            key: const Key('changeProfilePhoto'),
            tooltip: context.l10n.changeProfilePhoto,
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

/// One text field with a counter; returns the trimmed text, or null when cancelled.
class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.title,
    required this.initial,
    required this.maxLength,
    required this.validate,
    required this.multiline,
  });

  final String title;
  final String initial;
  final int maxLength;
  final String? Function(String) validate;
  final bool multiline;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final error = widget.validate(_controller.text);
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('profileField'),
      controller: _controller,
      autofocus: true,
      maxLength: widget.maxLength,
      minLines: 1,
      maxLines: widget.multiline ? 4 : 1,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(errorText: _error),
      onSubmitted: widget.multiline ? null : (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      TextButton(
        key: const Key('profileSave'),
        onPressed: _save,
        child: Text(context.l10n.save),
      ),
    ],
  );
}
