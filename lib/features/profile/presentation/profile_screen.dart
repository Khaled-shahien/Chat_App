import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../media/presentation/group_photo.dart';
import '../domain/profile.dart';
import 'profile_photo.dart';
import 'profile_providers.dart';

/// My profile: photo (choose or remove), display name and username.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: switch (me) {
        AsyncData(:final value?) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            Center(child: _PhotoHeader(profile: value)),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Name'),
              subtitle: Text(value.displayName),
            ),
            ListTile(
              leading: const Icon(Icons.alternate_email),
              title: const Text('Username'),
              subtitle: Text('@${value.username}'),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'Your photo is visible to signed-in users, except people you blocked or who '
                'blocked you.',
              ),
            ),
          ],
        ),
        AsyncError(:final error) => Center(child: Text(describeFailure(error))),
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
              title: const Text('Choose photo'),
              onTap: () => Navigator.pop(s, 'choose'),
            ),
            if (widget.profile.photoPath != null)
              ListTile(
                key: const Key('removeProfilePhoto'),
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove photo'),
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
            .showSnackBar(SnackBar(content: Text(describeFailure(e))));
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
            tooltip: 'Change profile photo',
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
