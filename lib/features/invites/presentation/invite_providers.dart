import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_invite_preview.dart';
import '../domain/invite.dart';

final invitePreviewSourceProvider = Provider<InvitePreviewSource>(
  (ref) => SupabaseInvitePreview(
    idToken: () => ref.read(authRepositoryProvider).idToken(),
  ),
);

final invitePreviewProvider = FutureProvider.autoDispose
    .family<InvitePreview, String>(
      (ref, code) => ref.watch(invitePreviewSourceProvider).preview(code),
    );

/// Makes a new invite code; overridable in tests.
final inviteCodeGeneratorProvider = Provider<String Function()>(
  (ref) => InviteLinks.newCode,
);

/// Opens the system share sheet with [text]. [origin] anchors the sheet on tablets.
typedef ShareText = Future<void> Function(
  String text, {
  String? subject,
  Rect? origin,
});

final shareTextProvider = Provider<ShareText>(
  (ref) =>
      (text, {subject, origin}) => SharePlus.instance
          .share(
            ShareParams(
              text: text,
              subject: subject,
              sharePositionOrigin: origin,
            ),
          )
          .then((_) {}),
);
