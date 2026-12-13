/// Why a user or message is reported. The wire values are the ones the Firestore rules accept.
enum ReportReason {
  spam('spam', 'Spam'),
  harassment('harassment', 'Harassment or bullying'),
  inappropriate('inappropriate', 'Inappropriate content'),
  impersonation('impersonation', 'Pretending to be someone else'),
  other('other', 'Something else');

  const ReportReason(this.wire, this.label);

  final String wire;
  final String label;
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
}
