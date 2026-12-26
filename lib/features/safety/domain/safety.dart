/// Why a user or message is reported. The wire values are the ones the Firestore rules accept.
enum ReportReason {
  spam('spam'),
  harassment('harassment'),
  inappropriate('inappropriate'),
  impersonation('impersonation'),
  other('other');

  const ReportReason(this.wire);

  final String wire;
}

/// A report as the client submits it. Reports are create-only: nobody can read them from the
/// app, they are reviewed in the Firebase console.
class Report {
  const Report({
    required this.reporterId,
    required this.targetUid,
    required this.reason,
    this.conversationId,
    this.messageId,
    this.note,
  });

  final String reporterId;
  final String targetUid;
  final ReportReason reason;
  final String? conversationId;
  final String? messageId;
  final String? note;
}

abstract final class ReportPolicy {
  static const maxNoteLength = 500;

  /// Trimmed note, or null when empty. Longer notes are cut to the limit the rules enforce.
  static String? normalizeNote(String? raw) {
    final t = raw?.trim() ?? '';
    if (t.isEmpty) return null;
    return t.length <= maxNoteLength ? t : t.substring(0, maxNoteLength);
  }
}

abstract final class BlockPolicy {
  /// Document id of a block, as the rules require: `{blocker}_{blocked}`.
  static String blockId(String blocker, String blocked) =>
      '${blocker}_$blocked';

  /// Multi-path update that turns the Realtime Database mirror `blocks/{me}` from [current]
  /// into [wanted]: `true` for new blocks, `null` (delete) for lifted ones. Empty when in sync.
  static Map<String, Object?> mirrorUpdate(
    Set<String> current,
    Set<String> wanted,
  ) => {
    for (final uid in wanted.difference(current)) uid: true,
    for (final uid in current.difference(wanted)) uid: null,
  };

  /// In a group, content from someone I blocked is collapsed for me (they can still post; the
  /// other members see it as usual). Direct chats never get here: the rules stop the message.
  static bool hides({
    required bool isGroup,
    required String senderId,
    required String me,
    required Set<String> blocked,
  }) => isGroup && senderId != me && blocked.contains(senderId);

  /// Typers minus people I blocked (their typing stays hidden from me in every chat).
  static List<String> visibleTypers(List<String> typers, Set<String> blocked) =>
      blocked.isEmpty
      ? typers
      : [
          for (final t in typers)
            if (!blocked.contains(t)) t,
        ];
}
