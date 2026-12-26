import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// Why something could not be shown, with a button that loads it again.
class TryAgain extends StatelessWidget {
  const TryAgain({super.key, required this.message, required this.onPressed});

  final String message;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: onPressed,
            child: Text(context.l10n.tryAgain),
          ),
        ],
      ),
    ),
  );
}
