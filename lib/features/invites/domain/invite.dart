import 'dart:math';

/// Group invite links: `https://<host>/join/<code>`, where the code is 22 random letters and
/// digits (about 131 bits). Mirrors `firestore.rules` and the `invite-preview` function.
abstract final class InviteLinks {
  static const host = 'khaledshahien-chat-dev.web.app';
  static const codeLength = 22;
  static const _alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  static final _code = RegExp(r'^[A-Za-z0-9]{22}$');

  static String newCode([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(
      codeLength,
      (_) => _alphabet[r.nextInt(_alphabet.length)],
    ).join();
  }

  static String linkFor(String code) => 'https://$host/join/$code';

  static bool isCode(String s) => _code.hasMatch(s);

  /// The code in a pasted link (any of our hosts' `/join/<code>`) or a bare code; else null.
  static String? parse(String input) {
    final s = input.trim();
    if (isCode(s)) return s;
    final uri = Uri.tryParse(s);
    if (uri == null || uri.host != host) return null;
    final segments = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if (segments.length != 2 || segments.first != 'join') return null;
    return isCode(segments[1]) ? segments[1] : null;
  }
}

/// What someone holding an invite code may see before joining.
class InvitePreview {
  const InvitePreview({
    required this.conversationId,
    required this.name,
    required this.memberCount,
    required this.member,
    this.photoUrl,
  });

  final String conversationId;
  final String name;
  final int memberCount;
  final String? photoUrl;

  /// I am already in this group.
  final bool member;
}

abstract interface class InvitePreviewSource {
  /// Throws `InviteNotFoundFailure` for an unknown, reset or turned-off link.
  Future<InvitePreview> preview(String code);
}
