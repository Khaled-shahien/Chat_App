import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../presence/presentation/presence_providers.dart';
import '../domain/safety.dart';
import 'safety_providers.dart';
import '../../../l10n/l10n.dart';

void _snack(ScaffoldMessengerState messenger, String text) =>
    messenger.showSnackBar(SnackBar(content: Text(text)));

/// Asks first, then blocks. Returns true once the block is stored.
Future<bool> confirmAndBlock(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String name,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(l.blockTitle(name)),
      content: Text(l.blockBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('confirmBlock'),
          onPressed: () => Navigator.pop(d, true),
          child: Text(l.block),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  try {
    await ref
        .read(safetyRepositoryProvider)
        .block(ref.read(currentUidProvider), uid);
    _snack(messenger, l.nameBlocked(name));
    return true;
  } catch (e) {
    _snack(messenger, l.failure(e));
    return false;
  }
}

Future<void> unblock(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String name,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = context.l10n;
  final me = ref.read(currentUidProvider);
  try {
    // Lift the presence block first, so the chat header can read their status as soon as the
    // Firestore change below re-subscribes it. The mirror listener re-syncs if this fails.
    try {
      final remaining = {...?ref.read(blockedUidsProvider).value}..remove(uid);
      await ref.read(presenceRepositoryProvider).syncBlocks(me, remaining);
    } catch (_) {
      // Not fatal: the mirror listener re-syncs after the Firestore change.
    }
    await ref.read(safetyRepositoryProvider).unblock(me, uid);
    _snack(messenger, l.nameUnblocked(name));
  } catch (e) {
    _snack(messenger, l.failure(e));
  }
}

/// Report a user, or one of their messages. Optionally blocks them in the same step.
Future<void> showReportSheet(
  BuildContext context,
  WidgetRef ref, {
  required String targetUid,
  required String targetName,
  String? conversationId,
  String? messageId,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = context.l10n;
  final result = await showModalBottomSheet<(ReportReason, String?, bool)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportForm(
      title: messageId == null ? l.reportName(targetName) : l.reportMessage,
      alreadyBlocked:
          ref.read(blockedUidsProvider).value?.contains(targetUid) ?? false,
    ),
  );
  if (result == null || !context.mounted) return;
  final (reason, note, alsoBlock) = result;
  final me = ref.read(currentUidProvider);
  final repo = ref.read(safetyRepositoryProvider);
  try {
    await repo.report(
      Report(
        reporterId: me,
        targetUid: targetUid,
        reason: reason,
        conversationId: conversationId,
        messageId: messageId,
        note: note,
      ),
    );
    if (alsoBlock) await repo.block(me, targetUid);
    _snack(
      messenger,
      alsoBlock ? l.reportedAndBlocked(targetName) : l.reportThanks,
    );
  } catch (e) {
    _snack(messenger, l.failure(e));
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.title, required this.alreadyBlocked});

  final String title;
  final bool alreadyBlocked;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  ReportReason? _reason;
  bool _alsoBlock = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            RadioGroup<ReportReason>(
              groupValue: _reason,
              onChanged: (r) => setState(() => _reason = r),
              child: Column(
                children: [
                  for (final r in ReportReason.values)
                    RadioListTile<ReportReason>(
                      key: Key('reason_${r.wire}'),
                      value: r,
                      title: Text(context.l10n.reportReason(r)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: TextField(
                key: const Key('reportNote'),
                controller: _note,
                maxLength: ReportPolicy.maxNoteLength,
                maxLines: 3,
                minLines: 1,
                decoration: InputDecoration(
                  labelText: context.l10n.detailsOptional,
                ),
              ),
            ),
            if (!widget.alreadyBlocked)
              CheckboxListTile(
                key: const Key('alsoBlock'),
                value: _alsoBlock,
                onChanged: (v) => setState(() => _alsoBlock = v ?? false),
                title: Text(context.l10n.alsoBlock),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: FilledButton(
                key: const Key('sendReport'),
                onPressed: _reason == null
                    ? null
                    : () => Navigator.pop(context, (
                        _reason!,
                        _note.text,
                        _alsoBlock,
                      )),
                child: Text(context.l10n.sendReport),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
