import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/avatar.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import 'image_picking.dart';
import 'media_providers.dart';
import '../../../l10n/l10n.dart';

/// A group's avatar: its photo, or the group icon while there is none, it loads, or it fails.
class GroupPhotoAvatar extends StatelessWidget {
  const GroupPhotoAvatar({
    super.key,
    required this.label,
    this.photoPath,
    this.radius = 24,
  });

  final String label;
  final String? photoPath;
  final double radius;

  @override
  Widget build(BuildContext context) => PhotoAvatar(
    label: label,
    photoPath: photoPath,
    radius: radius,
    group: true,
  );
}

/// A round photo from private storage (via a signed URL, or the bytes this device just
/// uploaded), or the initials / group avatar while there is none, it loads, or it fails.
class PhotoAvatar extends ConsumerWidget {
  const PhotoAvatar({
    super.key,
    required this.label,
    this.photoPath,
    this.radius = 24,
    this.group = false,
  });

  final String label;
  final String? photoPath;
  final double radius;
  final bool group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback = Avatar(label: label, radius: radius, group: group);
    final path = photoPath;
    if (path == null) return fallback;
    final local = ref.watch(localMediaProvider.select((m) => m[path]));
    final ImageProvider? image = local != null
        ? MemoryImage(local)
        : switch (ref.watch(photoUrlProvider(path))) {
            AsyncData(:final value) => NetworkImage(value),
            _ => null,
          };
    if (image == null) return fallback;
    return Semantics(
      label: context.l10n.photoOf(label),
      image: true,
      excludeSemantics: true,
      child: ClipOval(
        child: SizedBox.square(
          dimension: radius * 2,
          child: Image(
            image: image,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallback,
          ),
        ),
      ),
    );
  }
}

/// A signed URL for a photo. Unlike message media, a refusal (say, a user who blocked me) is
/// remembered for a few minutes, so lists do not ask the server again on every rebuild.
final photoUrlProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  path,
) async {
  try {
    return await ref.watch(signedUrlProvider(path).future);
  } catch (_) {
    final link = ref.keepAlive();
    final timer = Timer(const Duration(minutes: 3), link.close);
    ref.onDispose(timer.cancel);
    rethrow;
  }
});

/// Uploads a new group photo and records the change; returns false if I cancelled picking.
/// Throws the failure if the upload or the change is refused.
Future<bool> changeGroupPhoto(
  WidgetRef ref,
  String conversationId, {
  ImagePicking? picking,
}) async {
  final image = await (picking ?? ImagePicking()).groupPhoto();
  if (image == null) return false;
  final store = ref.read(groupPhotoStoreProvider);
  final ticket = await store.requestGroupPhotoUpload(
    conversationId: conversationId,
    contentType: image.mime,
    size: image.bytes.length,
  );
  await ref
      .read(mediaRepositoryProvider)
      .upload(ticket, image.bytes, contentType: image.mime);
  ref.read(localMediaProvider.notifier).put(ticket.path, image.bytes);
  await ref
      .read(conversationRepositoryProvider)
      .setGroupPhoto(
        conversationId,
        me: ref.read(currentUidProvider),
        path: ticket.path,
      );
  _cleanup(ref, conversationId);
  return true;
}

Future<void> removeGroupPhoto(WidgetRef ref, String conversationId) async {
  await ref
      .read(conversationRepositoryProvider)
      .setGroupPhoto(conversationId, me: ref.read(currentUidProvider));
  _cleanup(ref, conversationId);
}

/// Best effort: old files are also removed by the next change.
void _cleanup(WidgetRef ref, String conversationId) {
  ref.read(groupPhotoStoreProvider).cleanupGroupPhotos(conversationId).ignore();
}
