import 'package:flutter/material.dart';

import '../../media/presentation/chat_image.dart';
import '../../media/presentation/document_message.dart';
import 'location_message.dart';
import '../../media/presentation/voice_message.dart';
import '../domain/mentions.dart';
import '../domain/message.dart';
import 'outgoing_uploads.dart';
import '../../../core/widgets/icons.dart';
import '../../../core/written_text.dart';
import '../../../core/chat_colors.dart';
import '../../../l10n/l10n.dart';

/// One chat bubble. Mine align to the end, theirs to the start (RTL-aware).
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    this.status,
    this.senderName,
    this.onImageTap,
    this.replyPlaceholder,
    this.replyText,
    this.starred = false,
    this.onReplyTap,
    this.replyAuthor,
    this.leading,
    this.mentionNames = const [],
    this.myName,
  });

  /// Names of the people this message mentions, to make them stand out in its text.
  final List<String> mentionNames;

  /// Mine among [mentionNames], if I am one of them.
  final String? myName;

  /// Beside others' messages in groups: the sender's photo on the last message of a run,
  /// an equal gap on the others so bubbles line up.
  final Widget? leading;

  /// Tapping the quote jumps to the quoted message.
  final VoidCallback? onReplyTap;

  /// Who wrote the quoted message ("You" or their name); null hides the line.
  final String? replyAuthor;

  /// I starred this message (only I see the star).
  final bool starred;

  final VoidCallback? onImageTap;

  /// Shown instead of the quoted text, when the quoted message was deleted for everyone or
  /// is from someone I blocked.
  final String? replyPlaceholder;

  /// What the quoted message says, when it is loaded. The preview inside a reply is written by
  /// the person who replies, so it is only shown when the original is not at hand.
  final String? replyText;

  final Message message;
  final bool mine;

  /// Shown on my messages only.
  final MessageStatus? status;

  /// Shown above the text in group chats for messages from others.
  final String? senderName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ChatColors.of(context);
    final bg = mine ? colors.mine : colors.theirs;
    final fg = mine ? colors.onMine : colors.onTheirs;
    final soft = mine ? colors.onMineSoft : colors.onTheirsSoft;
    final deleted = message.deletedForEveryone;
    final image = deleted
        ? null
        : message.attachments.where((a) => a.isImage).firstOrNull;
    final voice = deleted
        ? null
        : message.attachments.where((a) => a.isAudio).firstOrNull;
    final location = deleted || message.type != MessageType.location
        ? null
        : message.location;
    final document = deleted || message.type != MessageType.file
        ? null
        : message.attachments.where((a) => a.isDocument).firstOrNull;
    final text = message.text ?? '';
    final time = message.createdAt == null
        ? ''
        : context.l10n.clock(message.createdAt!);

    final lead = mine ? null : leading;
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth:
            MediaQuery.sizeOf(context).width * (lead == null ? 0.78 : 0.70),
      ),
      child: Container(
        margin: lead == null
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 2)
            : const EdgeInsetsDirectional.fromSTEB(6, 2, 12, 2),
        padding: image == null
            ? const EdgeInsets.fromLTRB(12, 8, 10, 6)
            : const EdgeInsets.fromLTRB(4, 4, 4, 6),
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
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.person(senderName!),
                ),
              ),
            if (message.forwarded && !deleted)
              Padding(
                key: const Key('forwardedLabel'),
                padding: image == null
                    ? const EdgeInsets.only(bottom: 2)
                    : const EdgeInsets.fromLTRB(6, 2, 6, 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(forwardIcon, size: 14, color: soft),
                    const SizedBox(width: 4),
                    Text(
                      context.l10n.forwarded,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: soft,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            if (message.replyTo != null)
              _ReplyPreview(
                reply: message.replyTo!,
                text: replyText,
                color: fg,
                placeholder: replyPlaceholder,
                author: replyAuthor,
                onTap: onReplyTap,
              ),
            if (image != null) ChatImage(attachment: image, onTap: onImageTap),
            if (voice != null) VoiceNoteBody(attachment: voice, color: fg),
            if (document != null) DocumentBody(attachment: document, color: fg),
            if (location != null) LocationBody(location: location, color: fg),
            if (deleted || text.isNotEmpty)
              Padding(
                padding: image == null
                    ? EdgeInsets.zero
                    : const EdgeInsets.fromLTRB(8, 6, 6, 0),
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (deleted)
                        TextSpan(text: context.l10n.deletedMessage)
                      else
                        for (final p in MentionPolicy.split(text, mentionNames))
                          TextSpan(
                            text: p.text,
                            style: !p.mention
                                ? null
                                : TextStyle(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                    backgroundColor: p.text == '@$myName'
                                        ? theme.colorScheme.primary.withValues(
                                            alpha: 0.12,
                                          )
                                        : null,
                                  ),
                          ),
                    ],
                  ),
                  textDirection: deleted ? null : writtenDirection(text),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: deleted ? soft : fg,
                    fontStyle: deleted ? FontStyle.italic : null,
                  ),
                ),
              ),
            const SizedBox(height: 2),
            Padding(
              padding: image == null
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (starred && !deleted) ...[
                    Icon(
                      Icons.star,
                      key: const Key('starredIcon'),
                      size: 14,
                      color: soft,
                      semanticLabel: context.l10n.starred,
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (message.editedAt != null && !deleted)
                    Text(
                      '${context.l10n.edited} · ',
                      style: theme.textTheme.labelSmall?.copyWith(color: soft),
                    ),
                  Text(
                    time,
                    style: theme.textTheme.labelSmall?.copyWith(color: soft),
                  ),
                  if (mine && status != null) ...[
                    const SizedBox(width: 4),
                    StatusIcon(
                      status: status!,
                      color: soft,
                      readColor: colors.read,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: lead == null
          ? bubble
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 8,
                    bottom: 2,
                  ),
                  child: lead,
                ),
                Flexible(child: bubble),
              ],
            ),
    );
  }
}

/// My image that is still uploading (or failed), shown where the message will appear.
class UploadBubble extends StatelessWidget {
  const UploadBubble({
    super.key,
    required this.upload,
    required this.onRetry,
    required this.onCancel,
  });

  final OutgoingUpload upload;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = upload.caption?.trim() ?? '';
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: ChatColors.of(context).mine,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (upload.document != null)
                UploadingDocument(
                  upload: upload,
                  onRetry: onRetry,
                  onCancel: onCancel,
                )
              else if (upload.voice != null)
                UploadingVoice(
                  upload: upload,
                  onRetry: onRetry,
                  onCancel: onCancel,
                )
              else
                UploadingImage(
                  upload: upload,
                  onRetry: onRetry,
                  onCancel: onCancel,
                ),
              if (caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 6, 2),
                  child: Text(
                    caption,
                    textDirection: writtenDirection(caption),
                  ),
                ),
              if (upload.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 6, 2),
                  child: Text(
                    context.l10n.notSent,
                    style: TextStyle(color: scheme.error, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class StatusIcon extends StatelessWidget {
  const StatusIcon({
    super.key,
    required this.status,
    required this.color,
    required this.readColor,
  });

  final MessageStatus status;
  final Color color;
  final Color readColor;

  @override
  Widget build(BuildContext context) => switch (status) {
    MessageStatus.sending => Icon(
      Icons.schedule,
      size: 14,
      color: color,
      semanticLabel: context.l10n.statusSending,
    ),
    MessageStatus.sent => Icon(
      Icons.check,
      size: 14,
      color: color,
      semanticLabel: context.l10n.statusSent,
    ),
    MessageStatus.delivered => Icon(
      Icons.done_all,
      size: 14,
      color: color,
      semanticLabel: context.l10n.statusDelivered,
    ),
    MessageStatus.read => Icon(
      Icons.done_all,
      size: 14,
      color: readColor,
      semanticLabel: context.l10n.statusRead,
    ),
  };
}

class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({
    required this.reply,
    required this.color,
    this.placeholder,
    this.text,
    this.author,
    this.onTap,
  });

  final ReplyRef reply;
  final String? text;
  final Color color;
  final String? placeholder;
  final String? author;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: Key('replyQuote_${reply.messageId}'),
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 3,
          ),
        ),
        color: color.withValues(alpha: 0.06),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (author != null && placeholder == null)
            Text(
              author!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          Text(
            placeholder ??
                text ??
                context.l10n.storedPreview(null, reply.preview),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: placeholder != null
                ? const TextStyle(fontStyle: FontStyle.italic)
                : null,
          ),
        ],
      ),
    ),
  );
}

/// A group message from someone I blocked, collapsed to one line; Show reveals it for this
/// visit only.
class BlockedMessageBubble extends StatelessWidget {
  const BlockedMessageBubble({super.key, required this.onShow});

  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.block, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              context.l10n.blockedMessage,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
            TextButton(onPressed: onShow, child: Text(context.l10n.show)),
          ],
        ),
      ),
    );
  }
}

/// A centered group event line ("Sara added Omar").
class SystemLine extends StatelessWidget {
  const SystemLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 6),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
