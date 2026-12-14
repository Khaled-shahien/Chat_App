import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../media/presentation/group_photo.dart';
import '../../media/presentation/image_picking.dart';
import '../../media/presentation/media_providers.dart';
import '../../safety/presentation/safety_providers.dart';
import '../domain/profile.dart';
import 'profile_providers.dart';

/// A user's avatar: their profile photo, or their initials while there is none, it loads, it
/// is refused (one of us blocked the other), or it fails.
class UserAvatar extends ConsumerWidget {
  /// Watches [uid]'s profile for their photo.
  const UserAvatar({
    super.key,
    required this.uid,
    required this.label,
    this.radius = 24,
  }) : _known = null;

  /// Uses an already loaded [profile] (search results) instead of watching it.
  UserAvatar.of(Profile profile, {super.key, this.radius = 24})
    : uid = profile.uid,
      label = profile.displayName,
      _known = profile;

  final String uid;
  final String label;
  final double radius;
  final Profile? _known;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final iBlocked =
        ref.watch(blockedUidsProvider).value?.contains(uid) ?? false;
    final path = iBlocked
        ? null
        : (_known ?? ref.watch(profileProvider(uid)).value)?.photoPath;
    return PhotoAvatar(label: label, photoPath: path, radius: radius);
  }
}

/// Uploads a new profile photo and saves it; returns false if I cancelled picking.
/// Throws the failure if the upload or the change is refused.
Future<bool> changeProfilePhoto(WidgetRef ref, {ImagePicking? picking}) async {
  final image = await (picking ?? ImagePicking()).groupPhoto();
  if (image == null) return false;
  final store = ref.read(profilePhotoStoreProvider);
  final ticket = await store.requestProfilePhotoUpload(
    contentType: image.mime,
    size: image.bytes.length,
  );
  await ref
      .read(mediaRepositoryProvider)
      .upload(ticket, image.bytes, contentType: image.mime);
  ref.read(localMediaProvider.notifier).put(ticket.path, image.bytes);
  await ref
      .read(profileRepositoryProvider)
      .setPhoto(ref.read(currentUidProvider), path: ticket.path);
  _cleanup(ref);
  return true;
}

Future<void> removeProfilePhoto(WidgetRef ref) async {
  await ref
      .read(profileRepositoryProvider)
      .setPhoto(ref.read(currentUidProvider));
  _cleanup(ref);
}

/// Best effort: old files are also removed by the next change.
void _cleanup(WidgetRef ref) {
  ref.read(profilePhotoStoreProvider).cleanupProfilePhotos().ignore();
}
