import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';

/// Bar under the app bar showing one pinned message at a time. Tapping it jumps to that message
/// (the screen then moves on to the next pin); a bar on the side shows which of the pins it is.
class PinnedBanner extends StatelessWidget {
  const PinnedBanner({
    super.key,
    required this.previews,
    required this.index,
    required this.onTap,
    this.onUnpin,
  });

  /// One line per visible pin, newest first.
  final List<String> previews;
  final int index;
  final VoidCallback onTap;

  /// Null when I may not unpin.
  final VoidCallback? onUnpin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = previews.length;
    final i = index % count;
    final title = count == 1
        ? context.l10n.pinnedMessage
        : context.l10n.pinnedMessageOf(i + 1, count);
    return Material(
      key: const Key('pinnedBanner'),
      color: scheme.surfaceContainerHigh,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          label: context.l10n.pinnedLabel(title, previews[i]),
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
            child: Row(
              children: [
                SizedBox(
                  width: 3,
                  height: 36,
                  child: Column(
                    children: [
                      for (var s = 0; s < count; s++)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 1),
                            decoration: BoxDecoration(
                              color: s == i
                                  ? scheme.primary
                                  : scheme.primary.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      Text(
                        previews[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (onUnpin != null)
                  IconButton(
                    key: const Key('unpinBanner'),
                    tooltip: context.l10n.unpin,
                    icon: const Icon(Icons.close),
                    onPressed: onUnpin,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      Icons.push_pin_outlined,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
