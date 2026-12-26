import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/presentation/drafts_provider.dart';
import '../../media/presentation/media_providers.dart';
import '../../notifications/presentation/push_providers.dart';
import '../../presence/presentation/presence_providers.dart';
import 'auth_providers.dart';

/// Longest wait for each server step. Without a connection these writes never answer, and a
/// person who taps "Sign out" must not stay signed in because of that.
const signOutStepLimit = Duration(seconds: 4);

/// Signs out of this device: no more pushes for this account, offline for others, and no images
/// or drafts of these chats left on the phone.
Future<void> signOut(WidgetRef ref) async {
  // Taken first: signing out leaves the screen that owns [ref].
  final push = ref.read(pushServiceProvider);
  final presence = ref.read(presenceRepositoryProvider);
  final auth = ref.read(authRepositoryProvider);
  final images = ref.read(mediaDiskCacheProvider);
  final drafts = ref.read(draftsProvider.notifier);
  // While still signed in: the rules need auth to remove the device and end the session.
  await Future.wait([
    _atMost(push.unregister()),
    _atMost(presence.disconnect()),
    _atMost(drafts.forgetAll()),
  ]);
  await auth.signOut();
  await images.clear().catchError((Object _) {});
}

Future<void> _atMost(Future<void> step) =>
    step.timeout(signOutStepLimit).catchError((Object _) {});
