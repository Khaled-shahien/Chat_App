import 'package:flutter/material.dart';

/// One chat in the list: photo, name and time, and under them the last message with what is
/// new. Its height follows the text size.
class ConversationRow extends StatelessWidget {
  const ConversationRow({
    super.key,
    required this.photo,
    required this.title,
    required this.time,
    required this.preview,
    this.previewLead,
    this.previewColor,
    this.unread = 0,
    this.markedUnread = false,
    this.muted = false,
    this.pinned = false,
    this.mutedLabel = '',
    this.pinnedLabel = '',
    this.unreadLabel,
    this.onTap,
    this.onLongPress,
  });

  final Widget photo;
  final String title;
  final String time;
  final String preview;

  /// Before the preview, in the color of the app ("Draft:").
  final String? previewLead;

  /// Set when the preview is about now (someone is typing).
  final Color? previewColor;
  final int unread;

  /// Marked as unread by hand: a dot without a number.
  final bool markedUnread;
  final bool muted;
  final bool pinned;
  final String mutedLabel;
  final String pinnedLabel;
  final String? unreadLabel;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isNew = unread > 0 || markedUnread;
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    // Read out as one thing: name, time, last message, what is new.
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
          child: Row(
            children: [
              photo,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: isNew
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: isNew && !muted
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                            fontWeight: isNew ? FontWeight.w600 : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                if (previewLead case final lead?)
                                  TextSpan(
                                    text: '$lead ',
                                    style: TextStyle(color: scheme.primary),
                                  ),
                                TextSpan(text: preview),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: previewColor != null
                                ? quiet?.copyWith(color: previewColor)
                                : isNew
                                ? quiet?.copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  )
                                : quiet,
                          ),
                        ),
                        if (muted) _Sign(Icons.volume_off, mutedLabel),
                        if (pinned) _Sign(Icons.push_pin, pinnedLabel),
                        if (isNew)
                          _New(count: unread, muted: muted, label: unreadLabel),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 6),
    child: Icon(
      icon,
      size: 16,
      semanticLabel: label,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

/// How many messages are new, or a dot when the chat was marked by hand.
class _New extends StatelessWidget {
  const _New({required this.count, required this.muted, this.label});
  final int count;
  final bool muted;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = muted ? scheme.onSurfaceVariant : scheme.primary;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: Semantics(
        label: label,
        excludeSemantics: label != null,
        child: count == 0
            ? CircleAvatar(radius: 5, backgroundColor: color)
            : Container(
                constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: ShapeDecoration(
                  color: color,
                  shape: const StadiumBorder(),
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: muted ? scheme.surface : scheme.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
