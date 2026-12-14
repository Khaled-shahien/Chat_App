import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_media_repository.dart';
import '../domain/media_repository.dart';

final mediaRepositoryProvider = Provider<MediaRepository>(
  (ref) => SupabaseMediaRepository(idToken: () => ref.read(authRepositoryProvider).idToken()),
);

final groupPhotoStoreProvider = Provider<GroupPhotoStore>(
  (ref) => ref.watch(mediaRepositoryProvider) as GroupPhotoStore,
);

final profilePhotoStoreProvider = Provider<ProfilePhotoStore>(
  (ref) => ref.watch(mediaRepositoryProvider) as ProfilePhotoStore,
);

/// Signed download URL per storage path, kept until shortly before it expires so scrolling
/// back and forth does not call the function again (or bust the image cache key).
final signedUrlProvider = FutureProvider.autoDispose.family<String, String>((ref, path) async {
  final signed = await ref.watch(mediaRepositoryProvider).downloadUrl(path);
  final link = ref.keepAlive();
  final refreshIn = signed.expiresAt.difference(DateTime.now()) - const Duration(minutes: 5);
  final timer = Timer(refreshIn.isNegative ? Duration.zero : refreshIn, link.close);
  ref.onDispose(timer.cancel);
  return signed.url;
});

/// Bytes of images this device just sent, keyed by storage path, so the sender sees them
/// instantly without downloading what they uploaded. Memory only, cleared on restart.
final localMediaProvider = NotifierProvider<LocalMedia, Map<String, Uint8List>>(LocalMedia.new);

class LocalMedia extends Notifier<Map<String, Uint8List>> {
  static const _maxEntries = 30;

  @override
  Map<String, Uint8List> build() => const {};

  void put(String path, Uint8List bytes) {
    final next = {...state, path: bytes};
    while (next.length > _maxEntries) {
      next.remove(next.keys.first);
    }
    state = next;
  }
}
