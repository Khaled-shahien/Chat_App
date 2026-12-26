import 'package:flutter/material.dart';

import '../../../core/written_text.dart';
import '../../../l10n/l10n.dart';
import '../domain/mentions.dart';
import '../domain/message.dart';
import 'mention_suggestions.dart';

/// Where a message is written: text, attachments, voice, and the bar for a reply or an edit.
class MessageComposer extends StatelessWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onCancelReply,
    required this.onAttach,
    required this.onMic,
    required this.onCancelEdit,
    this.onChanged,
    this.replyTo,
    this.replyText,
    this.editing,
    this.focusNode,
    this.mentionable = const [],
    this.onMention,
  });

  /// Uids of the people that "@" offers; empty where nobody can be mentioned.
  final List<String> mentionable;

  /// Someone was picked from the list; their name is in the text now.
  final void Function(String uid, String name)? onMention;

  /// Set while the composer edits this message: the button saves instead of sending.
  final Message? editing;
  final VoidCallback onCancelEdit;
  final FocusNode? focusNode;

  final ValueChanged<String>? onChanged;

  final VoidCallback onAttach;
  final VoidCallback onMic;

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onCancelReply;
  final ReplyRef? replyTo;

  /// What the message in [replyTo] says, in the language on screen.
  final String? replyText;

  /// Puts "@Name " in place of what was typed since the "@" at [start].
  void _insert(int start, String uid, String name) {
    final value = controller.value;
    final text = '@$name ';
    controller.value = TextEditingValue(
      text: value.text.replaceRange(start, value.selection.baseOffset, text),
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    onMention?.call(uid, name);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (editing != null)
              ListTile(
                key: const Key('editBanner'),
                dense: true,
                leading: Icon(Icons.edit_outlined, color: scheme.primary),
                title: Text(context.l10n.editMessage),
                subtitle: Text(
                  context.l10n.written(
                    MessagePolicy.preview(editing!.text ?? ''),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: context.l10n.cancelEdit,
                  icon: const Icon(Icons.close),
                  onPressed: onCancelEdit,
                ),
              )
            else if (replyTo != null)
              ListTile(
                dense: true,
                leading: Icon(Icons.reply, color: scheme.primary),
                title: Text(
                  replyText ?? replyTo!.preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: context.l10n.cancelReply,
                  icon: const Icon(Icons.close),
                  onPressed: onCancelReply,
                ),
              ),
            if (mentionable.isNotEmpty && editing == null)
              ListenableBuilder(
                listenable: controller,
                builder: (_, _) {
                  final typing = MentionPolicy.typing(
                    controller.text,
                    controller.selection.isCollapsed
                        ? controller.selection.baseOffset
                        : -1,
                  );
                  if (typing == null) return const SizedBox.shrink();
                  return MentionSuggestions(
                    query: typing.query,
                    uids: mentionable,
                    onPick: (uid, name) => _insert(typing.start, uid, name),
                  );
                },
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (editing == null)
                  IconButton(
                    key: const Key('attach'),
                    tooltip: context.l10n.attach,
                    onPressed: onAttach,
                    icon: const Icon(Icons.attach_file),
                  ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) => TextField(
                      key: const Key('composer'),
                      textDirection: writtenDirection(controller.text),
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: onChanged,
                      minLines: 1,
                      maxLines: 6,
                      maxLength: MessagePolicy.maxTextLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: context.l10n.messageHint,
                        counterText: '',
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: scheme.primary),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ListenableBuilder(
                  listenable: controller,
                  // Empty composer: the button records a voice message instead.
                  builder: (_, _) => editing != null
                      ? IconButton.filled(
                          key: const Key('saveEdit'),
                          tooltip: context.l10n.saveEdit,
                          onPressed: controller.text.trim().isEmpty
                              ? null
                              : onSend,
                          icon: const Icon(Icons.check),
                        )
                      : controller.text.trim().isEmpty
                      ? IconButton.filled(
                          key: const Key('mic'),
                          tooltip: context.l10n.recordVoice,
                          onPressed: onMic,
                          icon: const Icon(Icons.mic),
                        )
                      : IconButton.filled(
                          key: const Key('send'),
                          tooltip: context.l10n.send,
                          onPressed: onSend,
                          icon: const Icon(Icons.send),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
