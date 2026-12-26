import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// Asks before something that cannot be undone, or that loses work. True only when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  Key? actionKey,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(d.l10n.cancel),
          ),
          FilledButton(
            key: actionKey,
            onPressed: () => Navigator.pop(d, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
