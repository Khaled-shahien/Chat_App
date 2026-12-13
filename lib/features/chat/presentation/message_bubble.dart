import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../domain/message.dart';

/// One chat bubble. Mine align to the end, theirs to the start (RTL-aware).
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    this.status,
    this.senderName,
  });

  final Message message;
  final bool mine;

  /// Shown on my messages only.
  final MessageStatus? status;

  /// Shown above the text in group chats for messages from others.
  final String? senderName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = mine ? scheme.primaryContainer : scheme.surfaceContainerHighest;
    final fg = mine ? scheme.onPrimaryContainer : scheme.onSurface;
    final deleted = message.deletedForEveryone;
    final time = message.createdAt == null
        ? ''
        : DateFormat.Hm().format(message.createdAt!.toLocal());

    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(16),
              topEnd: const Radius.circular(16),
              bottomStart: Radius.circular(mine ? 16 : 4),
              bottomEnd: Radius.circular(mine ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (senderName != null)
                Text(
                  senderName!,
                  style: theme.textTheme.labelMedium?.copyWith(color: scheme.primary),
                ),
              if (message.replyTo != null) _ReplyPreview(reply: message.replyTo!, color: fg),
              Text(
                deleted ? 'This message was deleted' : (message.text ?? ''),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: deleted ? fg.withValues(alpha: 0.6) : fg,
                  fontStyle: deleted ? FontStyle.italic : null,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.editedAt != null && !deleted)
                    Text('edited · ',
                        style: theme.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.6))),
                  Text(time,
                      style: theme.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.6))),
                  if (mine && status != null) ...[
                    const SizedBox(width: 4),
                    StatusIcon(status: status!, color: fg.withValues(alpha: 0.6), readColor: scheme.primary),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StatusIcon extends StatelessWidget {
  const StatusIcon({super.key, required this.status, required this.color, required this.readColor});

  final MessageStatus status;
  final Color color;
  final Color readColor;

  @override
  Widget build(BuildContext context) => switch (status) {
        MessageStatus.sending =>
          Icon(Icons.schedule, size: 14, color: color, semanticLabel: 'Sending'),
        MessageStatus.sent => Icon(Icons.check, size: 14, color: color, semanticLabel: 'Sent'),
        MessageStatus.read =>
          Icon(Icons.done_all, size: 14, color: readColor, semanticLabel: 'Read'),
      };
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({required this.reply, required this.color});

  final ReplyRef reply;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: Theme.of(context).colorScheme.primary, width: 3),
          ),
          color: color.withValues(alpha: 0.06),
        ),
        child: Text(reply.preview, maxLines: 2, overflow: TextOverflow.ellipsis),
      );
}
