import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/icons.dart';
import '../../../core/chat_colors.dart';
import '../../../core/failure.dart';
import '../../../core/time_format.dart';
import '../../../core/widgets/action_sheet.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/try_again.dart';
import '../../media/presentation/group_photo.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/domain/read_receipts.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../notifications/presentation/push_providers.dart';
import '../../presence/presentation/presence_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/drafts.dart';
import '../domain/forwarding.dart';
import '../domain/mentions.dart';
import '../domain/reactions.dart';
import '../domain/starred.dart';
import '../domain/hidden.dart';
import '../domain/message_info.dart';
import '../domain/message.dart';
import '../../media/presentation/chat_image.dart';
import '../../media/presentation/image_picking.dart';
import '../../media/presentation/image_send_screen.dart';
import 'chat_providers.dart';
import 'composer.dart';
import 'drafts_provider.dart';
import 'forward_sheet.dart';
import 'hidden_actions.dart';
import 'message_info_sheet.dart';
import 'message_bubble.dart';
import 'reaction_widgets.dart';
import 'outgoing_uploads.dart';
import '../../media/presentation/document_picking.dart';
import 'location_message.dart';
import 'voice_record_bar.dart';
import '../../safety/presentation/safety_actions.dart';
import '../../safety/presentation/safety_providers.dart';
import '../../safety/domain/safety.dart';
import '../../profile/presentation/profile_photo.dart';
import 'swipe_to_reply.dart';
import 'pin_banner.dart';
import 'message_search_screen.dart';
import '../../../l10n/l10n.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    this.focusMessageId,
  });

  final String conversationId;

  /// Scrolled to once the messages load (opened from Starred messages).
  final String? focusMessageId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();

  /// The message whose text the composer is editing, if any.
  Message? _editing;

  /// What I was writing when the edit began; it comes back when the edit ends.
  TextEditingValue _beforeEdit = TextEditingValue.empty;
  ReplyRef? _replyBeforeEdit;
  final _scroll = ScrollController();
  ReplyRef? _replyTo;

  /// People I picked after an "@", by uid, with the name that went into the text.
  final _picked = <String, String>{};

  /// Keeps what I write when I leave; see [Drafts].
  late final Drafts _drafts;

  /// Far enough from the newest message to need a way back to it.
  bool _away = false;

  /// The newest message when I scrolled away: what came after it is new to me.
  String? _newestWhenLeft;

  /// Group messages from blocked people that I chose to show on this visit.
  final _revealed = <String>{};

  /// Which pin the banner shows; it moves on to the next one after each jump.
  int _pinIndex = 0;

  /// Keys of the message rows built so far, to scroll a pinned message into view.
  final _rowKeys = <String, GlobalKey>{};

  /// Briefly tinted after jumping to it.
  String? _highlighted;

  /// The jump to [ChatScreen.focusMessageId] has been started.
  bool _focused = false;

  /// The voice recorder bar is showing in place of the composer.
  bool _recording = false;
  String? _lastMarkedId;
  late final _push = ref.read(pushServiceProvider);
  TypingSender? _typing;
  String? _typingKey;

  /// Created once the conversation (and its secret typing key) has loaded.
  TypingSender? _typingFor(String typingKey) {
    if (typingKey.length < 22) return null;
    if (_typingKey != typingKey) {
      _typing?.stop();
      _typingKey = typingKey;
      final repo = ref.read(presenceRepositoryProvider);
      final me = ref.read(currentUidProvider);
      _typing = TypingSender(
        write: ({required typing}) =>
            repo.setTyping(typingKey, me, typing: typing),
      );
    }
    return _typing;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    _push.setActiveConversation(widget.conversationId);
    _drafts = ref.read(draftsProvider.notifier);
    // The drafts may still be loading when the app was opened right into this chat.
    ref.listenManual(
      draftsProvider.select((d) => d[widget.conversationId]),
      (_, draft) => _restoreDraft(draft),
      fireImmediately: true,
    );
  }

  bool _draftRestored = false;

  void _restoreDraft(Draft? draft) {
    if (draft == null || _draftRestored) return;
    _draftRestored = true;
    if (_input.text.isNotEmpty || _editing != null) return;
    _picked.addAll(draft.mentions);
    _input.value = TextEditingValue(
      text: draft.text,
      selection: TextSelection.collapsed(offset: draft.text.length),
    );
  }

  /// An edit is not a draft: what I was writing before it is.
  Draft _draftToKeep() {
    final text = _editing == null ? _input.text : _beforeEdit.text;
    return Draft(
      text: text,
      mentions: {
        for (final uid in MentionPolicy.stillIn(text, _picked))
          uid: _picked[uid]!,
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _push.setActiveConversation(null);
    _typing?.stop();
    final keep = _draftToKeep();
    // Providers must not change while the screen is being taken down.
    scheduleMicrotask(() => _drafts.keep(widget.conversationId, keep));
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pushes should arrive again while the app is in the background.
    _push.setActiveConversation(
      state == AppLifecycleState.resumed ? widget.conversationId : null,
    );
    if (state != AppLifecycleState.resumed) {
      _typing?.stop();
      // The system may end the app from here on.
      _drafts.keep(widget.conversationId, _draftToKeep());
    } else if (ref.read(chatMessagesProvider(widget.conversationId)).value
        case final messages?) {
      // What came while the app was in the background is on screen now.
      _markReadIfNeeded(messages);
    }
  }

  void _onScroll() {
    // The list is reversed: maxScrollExtent is the oldest message.
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
      ref
          .read(chatMessagesProvider(widget.conversationId).notifier)
          .loadOlder();
    }
    final away = _scroll.position.pixels > 400;
    if (away == _away) return;
    setState(() {
      _away = away;
      _newestWhenLeft = ref
          .read(chatMessagesProvider(widget.conversationId))
          .value
          ?.firstOrNull
          ?.id;
    });
  }

  /// Messages from others that came after I scrolled away.
  int _newSince(String me) =>
      (ref.watch(chatMessagesProvider(widget.conversationId)).value ??
              const <Message>[])
          .takeWhile((m) => m.id != _newestWhenLeft)
          .where((m) => m.senderId != me && m.type != MessageType.system)
          .length;

  /// The [members] that "@" offers: whoever wrote last comes first.
  List<String> _mentionable({
    required Iterable<String> members,
    required List<Message> messages,
    required Set<String> not,
  }) {
    final all = members.toSet().difference(not);
    return {
      for (final m in messages)
        if (all.contains(m.senderId)) m.senderId,
      ...all,
    }.toList();
  }

  void _toNewest() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return _scroll.jumpTo(0);
    // From far away a long ride through every message would only be in the way.
    if (_scroll.offset > 3000) _scroll.jumpTo(1500);
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _startEdit(Message m) {
    if (_editing == null) {
      _beforeEdit = _input.value;
      _replyBeforeEdit = _replyTo;
    }
    setState(() {
      _editing = m;
      _replyTo = null;
    });
    _input.value = TextEditingValue(
      text: m.text ?? '',
      selection: TextSelection.collapsed(offset: (m.text ?? '').length),
    );
    _inputFocus.requestFocus();
  }

  void _endEdit() {
    _input.value = _beforeEdit;
    _beforeEdit = TextEditingValue.empty;
    setState(() {
      _editing = null;
      _replyTo = _replyBeforeEdit;
      _replyBeforeEdit = null;
    });
  }

  void _saveEdit() {
    final m = _editing;
    if (m == null || MessagePolicy.normalizeText(_input.text) == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final last = ref
        .read(conversationProvider(widget.conversationId))
        .value
        ?.lastMessage;
    // False for unchanged text: nothing to save, so just leave edit mode.
    final saved = ref
        .read(chatSenderProvider)
        .editText(
          widget.conversationId,
          m,
          _input.text,
          wasLast: last?.id == m.id,
          onRejected: () =>
              messenger.showSnackBar(SnackBar(content: Text(l.editTooLate))),
        );
    if (saved) HapticFeedback.lightImpact();
    _typing?.stop();
    _endEdit();
  }

  void _send() {
    if (_editing != null) return _saveEdit();
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final ok = ref
        .read(chatSenderProvider)
        .sendText(
          widget.conversationId,
          _input.text,
          replyTo: _replyTo,
          mentions: MentionPolicy.stillIn(_input.text, _picked),
          onRejected: () =>
              messenger.showSnackBar(SnackBar(content: Text(l.messageNotSent))),
        );
    if (!ok) return;
    HapticFeedback.lightImpact();
    _typing?.stop();
    _input.clear();
    _picked.clear();
    _drafts.keep(widget.conversationId, const Draft(text: ''));
    setState(() => _replyTo = null);
    _toNewest();
  }

  Future<void> _attach() async {
    final source = await showActionSheet<String>(
      context: context,
      children: (sheet) => [
        ListTile(
          key: const Key('pickGallery'),
          leading: const Icon(Icons.photo_library_outlined),
          title: Text(sheet.l10n.gallery),
          onTap: () => Navigator.pop(sheet, 'gallery'),
        ),
        ListTile(
          key: const Key('pickCamera'),
          leading: const Icon(Icons.photo_camera_outlined),
          title: Text(sheet.l10n.camera),
          onTap: () => Navigator.pop(sheet, 'camera'),
        ),
        ListTile(
          key: const Key('pickDocument'),
          leading: const Icon(Icons.insert_drive_file_outlined),
          title: Text(sheet.l10n.document),
          subtitle: Text(sheet.l10n.documentHint),
          onTap: () => Navigator.pop(sheet, 'document'),
        ),
        ListTile(
          key: const Key('pickLocation'),
          leading: const Icon(Icons.location_on_outlined),
          title: Text(sheet.l10n.location),
          subtitle: Text(sheet.l10n.locationHint),
          onTap: () => Navigator.pop(sheet, 'location'),
        ),
      ],
    );
    if (source == null || !mounted) return;
    if (source == 'document') return _attachDocument();
    if (source == 'location') return _attachLocation();
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final PickResult picked;
    try {
      final picking = ImagePicking();
      picked = source == 'camera'
          ? await picking.fromCamera()
          : await picking.fromGallery();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.couldNotOpenPhotos)));
      return;
    }
    if (picked.skipped > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text(l.filesSkipped(picked.skipped))),
      );
    }
    if (picked.images.isEmpty || !mounted) return;
    final caption = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => ImageSendScreen(images: picked.images)),
    );
    if (caption == null || !mounted) return;
    final rejected = ref
        .read(outgoingUploadsProvider(widget.conversationId).notifier)
        .enqueue(picked.images, caption: caption, replyTo: _replyTo);
    if (rejected > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text(l.photosTooLarge(rejected))),
      );
    }
    setState(() => _replyTo = null);
  }

  Future<void> _attachLocation() async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final location = await showModalBottomSheet<SharedLocation>(
      context: context,
      showDragHandle: true,
      builder: (_) => const LocationConfirmSheet(),
    );
    if (location == null || !mounted) return;
    final ok = ref
        .read(chatSenderProvider)
        .sendLocation(
          widget.conversationId,
          location,
          replyTo: _replyTo,
          onRejected: () =>
              messenger.showSnackBar(SnackBar(content: Text(l.messageNotSent))),
        );
    if (ok) setState(() => _replyTo = null);
  }

  Future<void> _attachDocument() async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    void say(String m) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
    final DocumentPick pick;
    try {
      pick = await pickDocument();
    } catch (_) {
      say(l.couldNotOpenFiles);
      return;
    }
    if (!mounted) return;
    switch (pick) {
      case DocumentCancelled():
        return;
      case DocumentUnsupported(:final name):
        say(l.fileTypeRefused(name));
      case DocumentTooLarge(:final name):
        say(l.fileTooLarge(name));
      case DocumentPicked(:final document):
        ref
            .read(outgoingUploadsProvider(widget.conversationId).notifier)
            .enqueueDocument(document, replyTo: _replyTo);
        setState(() => _replyTo = null);
    }
  }

  void _sendVoice(PickedVoice voice) {
    final ok = ref
        .read(outgoingUploadsProvider(widget.conversationId).notifier)
        .enqueueVoice(voice, replyTo: _replyTo);
    if (!ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.voiceTooLarge)));
    }
    setState(() {
      _recording = false;
      _replyTo = null;
    });
  }

  void _openImage(Message m) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ImageViewerScreen(attachment: m.attachments.first, caption: m.text),
    ),
  );

  /// Only while the app is in front: a message that arrives behind a locked screen was not read,
  /// and the sender must not be told that it was.
  void _markReadIfNeeded(List<Message> messages) {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    final me = ref.read(currentUidProvider);
    final newest = messages.where((m) => !m.pending).firstOrNull;
    if (newest == null || newest.id == _lastMarkedId || newest.senderId == me) {
      return;
    }
    _lastMarkedId = newest.id;
    ref
        .read(chatSenderProvider)
        .markRead(
          widget.conversationId,
          isGroup: !Conversation.isDirectId(widget.conversationId),
          lastMessageId: newest.id,
        );
  }

  Future<void> _confirmDelete(Message m) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l.deleteForEveryoneTitle),
        content: Text(l.deleteForEveryoneBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('confirmDelete'),
            onPressed: () => Navigator.pop(d, true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final last = ref
        .read(conversationProvider(widget.conversationId))
        .value
        ?.lastMessage;
    if (_editing?.id == m.id) _endEdit();
    if (_replyTo?.messageId == m.id) setState(() => _replyTo = null);
    try {
      await ref
          .read(chatSenderProvider)
          .deleteForEveryone(
            widget.conversationId,
            m,
            wasLast: last?.id == m.id,
          );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            AppFailure.from(e) is PermissionFailure
                ? l.deleteTooLate
                : l.deleteFailed,
          ),
        ),
      );
    }
  }

  void _react(Message m, String emoji) {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    HapticFeedback.selectionClick();
    ref
        .read(chatSenderProvider)
        .react(
          widget.conversationId,
          m,
          emoji,
          onRejected: () =>
              messenger.showSnackBar(SnackBar(content: Text(l.reactionFailed))),
        );
  }

  Future<void> _forward(Message m) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final targets = await pickForwardTargets(context);
    if (targets == null || targets.isEmpty || !mounted) return;
    if (m.attachments.isNotEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l.forwarding)));
    }
    final failed = await ref
        .read(chatSenderProvider)
        .forward(
          widget.conversationId,
          m,
          targets,
          onRejected: () => messenger.showSnackBar(
            SnackBar(content: Text(l.forwardNotDelivered)),
          ),
        );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            failed == 0
                ? l.forwardedTo(targets.length)
                : failed == targets.length
                ? l.forwardFailed
                : l.forwardPartly(failed, targets.length),
          ),
        ),
      );
  }

  void _showReactors(Message m, List<ReactionGroup> groups, bool canReact) {
    final me = ref.read(currentUidProvider);
    final mineEmoji = m.reactions[me];
    showReactors(
      context,
      groups: groups,
      me: me,
      onRemoveMine: canReact && mineEmoji != null
          ? () => _react(m, mineEmoji)
          : null,
    );
  }

  void _startReply(Message m) {
    if (_editing != null) _endEdit();
    setState(
      () => _replyTo = ReplyRef(
        messageId: m.id,
        senderId: m.senderId,
        preview: MessagePolicy.summary(m),
      ),
    );
    _inputFocus.requestFocus();
  }

  /// Scrolls until [messageId]'s row is built, loading older pages when needed, then brings it
  /// into view and tints it for a moment. The list is reversed, so older means a larger offset.
  Future<void> _jumpTo(String messageId) async {
    final notifier = ref.read(
      chatMessagesProvider(widget.conversationId).notifier,
    );
    // Opened with a target: the list may not be laid out yet.
    for (var wait = 0; wait < 30 && mounted && !_scroll.hasClients; wait++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    for (var step = 0; step < 60 && mounted; step++) {
      await WidgetsBinding.instance.endOfFrame;
      final row = _rowKeys[messageId]?.currentContext;
      if (row != null && row.mounted) {
        await Scrollable.ensureVisible(
          row,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
        );
        if (!mounted) return;
        setState(() => _highlighted = messageId);
        Future<void>.delayed(const Duration(milliseconds: 1500), () {
          if (mounted && _highlighted == messageId) {
            setState(() => _highlighted = null);
          }
        });
        return;
      }
      if (!_scroll.hasClients) return;
      final pos = _scroll.position;
      if (pos.pixels >= pos.maxScrollExtent - 1) {
        // At the oldest loaded message: load another page, or give up.
        if (!notifier.hasMore) break;
        notifier.loadOlder();
        await Future<void>.delayed(const Duration(milliseconds: 300));
      } else {
        _scroll.jumpTo(
          (pos.pixels + pos.viewportDimension * 0.8).clamp(
            0,
            pos.maxScrollExtent,
          ),
        );
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.messageNotFound)));
    }
  }

  Future<void> _openSearch(bool isGroup) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => MessageSearchScreen(
          conversationId: widget.conversationId,
          isGroup: isGroup,
        ),
      ),
    );
    if (id != null && mounted) await _jumpTo(id);
  }

  void _setPinned(List<String> current, String messageId, bool pinned) {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final full = pinned && current.length >= PinPolicy.maxPins;
    setState(() => _pinIndex = 0);
    ref
        .read(chatSenderProvider)
        .setPinned(
          widget.conversationId,
          current,
          messageId,
          pinned: pinned,
          onRejected: () =>
              messenger.showSnackBar(SnackBar(content: Text(l.pinsFailed))),
        );
    if (full) {
      messenger.showSnackBar(SnackBar(content: Text(l.pinReplacedOldest)));
    }
  }

  void _onMessageLongPress(
    Message m, {
    required bool canReact,
    List<String>? pins,
    bool? starred,
  }) {
    // Nothing applies to a deleted message (no reply, copy, delete or report).
    if (m.deletedForEveryone) return;
    final current = m.reactions[ref.read(currentUidProvider)];
    // Otherwise closing the sheet hands focus back to the composer and the keyboard pops up.
    FocusManager.instance.primaryFocus?.unfocus();
    showActionSheet<void>(
      context: context,
      children: (sheet) => [
        if (canReact && m.type != MessageType.system)
          ReactionBar(
            current: current,
            onPick: (e) {
              Navigator.pop(sheet);
              _react(m, e);
            },
            onMore: () async {
              Navigator.pop(sheet);
              final e = await pickAnyEmoji(context);
              if (e != null && mounted) _react(m, e);
            },
          ),
        ListTile(
          leading: const Icon(Icons.reply),
          title: Text(sheet.l10n.reply),
          onTap: () {
            Navigator.pop(sheet);
            _startReply(m);
          },
        ),
        if (m.text != null && !m.deletedForEveryone)
          ListTile(
            leading: const Icon(Icons.copy),
            title: Text(sheet.l10n.copy),
            onTap: () {
              Navigator.pop(sheet);
              Clipboard.setData(ClipboardData(text: m.text!));
            },
          ),
        if (ForwardPolicy.canForward(m))
          ListTile(
            key: const Key('forwardMessage'),
            leading: const Icon(forwardIcon),
            title: Text(sheet.l10n.forward),
            onTap: () {
              Navigator.pop(sheet);
              _forward(m);
            },
          ),
        if (starred != null && StarPolicy.canStar(m))
          ListTile(
            key: Key(starred ? 'unstarMessage' : 'starMessage'),
            leading: Icon(starred ? Icons.star_outline : Icons.star),
            title: Text(starred ? sheet.l10n.unstar : sheet.l10n.star),
            onTap: () {
              Navigator.pop(sheet);
              final messenger = ScaffoldMessenger.of(context);
              final l = context.l10n;
              ref
                  .read(chatSenderProvider)
                  .setStarred(
                    widget.conversationId,
                    m.id,
                    starred: !starred,
                    onRejected: () => messenger.showSnackBar(
                      SnackBar(content: Text(l.starFailed)),
                    ),
                  );
            },
          ),
        if (pins != null && m.type != MessageType.system && m.createdAt != null)
          ListTile(
            key: Key(pins.contains(m.id) ? 'unpinMessage' : 'pinMessage'),
            leading: Icon(
              pins.contains(m.id) ? Icons.push_pin_outlined : Icons.push_pin,
            ),
            title: Text(
              pins.contains(m.id) ? sheet.l10n.unpin : sheet.l10n.pin,
            ),
            onTap: () {
              Navigator.pop(sheet);
              _setPinned(pins, m.id, !pins.contains(m.id));
            },
          ),
        if (MessagePolicy.canEdit(
          m,
          me: ref.read(currentUidProvider),
          now: DateTime.now(),
        ))
          ListTile(
            key: const Key('editMessage'),
            leading: const Icon(Icons.edit_outlined),
            title: Text(sheet.l10n.edit),
            onTap: () {
              Navigator.pop(sheet);
              _startEdit(m);
            },
          ),
        if (MessagePolicy.canDeleteForEveryone(
          m,
          me: ref.read(currentUidProvider),
          now: DateTime.now(),
        ))
          ListTile(
            key: const Key('deleteForEveryone'),
            leading: const Icon(Icons.delete_outline),
            title: Text(sheet.l10n.deleteForEveryone),
            onTap: () {
              Navigator.pop(sheet);
              _confirmDelete(m);
            },
          ),
        if (MessageInfo.canShow(m, me: ref.read(currentUidProvider)))
          ListTile(
            key: const Key('messageInfo'),
            leading: const Icon(Icons.info_outline),
            title: Text(sheet.l10n.messageInfoAction),
            onTap: () {
              Navigator.pop(sheet);
              showMessageInfo(
                context,
                message: m,
                conversationId: widget.conversationId,
              );
            },
          ),
        if (HidePolicy.canHide(m))
          ListTile(
            key: const Key('deleteForMe'),
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(sheet.l10n.deleteForMe),
            onTap: () {
              Navigator.pop(sheet);
              deleteForMe(
                context,
                ref,
                conversationId: widget.conversationId,
                messageId: m.id,
              );
            },
          ),
        if (m.senderId != ref.read(currentUidProvider) && !m.deletedForEveryone)
          ListTile(
            key: const Key('reportMessage'),
            leading: const Icon(Icons.flag_outlined),
            title: Text(sheet.l10n.report),
            onTap: () {
              Navigator.pop(sheet);
              showReportSheet(
                context,
                ref,
                targetUid: m.senderId,
                targetName: ref.read(displayNameProvider(m.senderId)),
                conversationId: widget.conversationId,
                messageId: m.id,
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUidProvider);
    final conversationAsync = ref.watch(
      conversationProvider(widget.conversationId),
    );
    final conversation = conversationAsync.value;
    final members =
        ref.watch(conversationMembersProvider(widget.conversationId)).value ??
        [];
    final hidden = ref.watch(hiddenViewProvider(widget.conversationId));
    final messages = ref
        .watch(chatMessagesProvider(widget.conversationId))
        .whenData(hidden.visible);
    // Newest first, to sit at the bottom of the reversed list above the latest message.
    final uploads = ref
        .watch(outgoingUploadsProvider(widget.conversationId))
        .reversed
        .toList();
    final otherId = conversation == null || conversation.isGroup
        ? null
        : conversation.otherMember(me);
    final title = conversation == null
        ? ''
        : conversation.isGroup
        ? (conversation.name ?? context.l10n.groupFallback)
        : ref.watch(displayNameProvider(otherId!));
    final isGroup = conversation?.isGroup ?? false;
    final others = ReadReceiptsPolicy.visible(
      members.where((m) => m.uid != me),
      enabled: ref.watch(readReceiptsEnabledProvider).value ?? true,
      isGroup: isGroup,
    );
    final myRole =
        members.where((m) => m.uid == me).firstOrNull?.groupRole ??
        GroupRole.none;
    final error = conversationAsync.error;
    // Removed from a group (or never a member): reads are denied from then on.
    final removed =
        (error != null && AppFailure.from(error) is PermissionFailure) ||
        (conversation != null && !conversation.memberIds.contains(me));
    // Anything else (a lost connection, a server problem) can be tried again.
    final failed = error != null && !removed;
    final iBlocked =
        otherId != null &&
        (ref.watch(blockedUidsProvider).value?.contains(otherId) ?? false);
    final canSend =
        !removed &&
        !failed &&
        !iBlocked &&
        (!isGroup || GroupPolicy.canSend(conversation!.permissions, myRole));
    final canPin =
        !removed &&
        conversation != null &&
        PinPolicy.canPin(conversation, myRole: myRole, iBlocked: iBlocked);
    final blockedNow = ref.watch(blockedUidsProvider).value ?? const <String>{};
    final starredIds =
        ref.watch(starredInProvider(widget.conversationId)).value ??
        const <String>{};
    // Pins that still exist and are not deleted, newest first.
    final pinned = <Message>[
      for (final id in conversation?.pinnedMessageIds ?? const <String>[])
        ?ref
            .watch(
              messageProvider((
                conversationId: widget.conversationId,
                messageId: id,
              )),
            )
            .value,
    ].where((m) => !m.deletedForEveryone).toList();
    final typingSender = canSend && conversation != null
        ? _typingFor(conversation.typingKey)
        : null;
    final typers = conversation == null || removed
        ? const <String>[]
        : BlockPolicy.visibleTypers(
            ref.watch(typingUsersProvider(conversation.typingKey)).value ??
                const <String>[],
            ref.watch(blockedUidsProvider).value ?? const {},
          );
    final typingLabel = context.l10n.typingBy([
      for (final uid in typers)
        ref.watch(profileProvider(uid)).value?.displayName.split(' ').first ??
            '…',
    ], group: isGroup);
    final String? subtitle;
    if (removed || conversation == null) {
      subtitle = null;
    } else if (typingLabel != null) {
      subtitle = typingLabel;
    } else if (isGroup) {
      subtitle =
          '${context.l10n.membersCount(conversation.memberIds.length)}'
          ' · ${context.l10n.tapForGroupInfo}';
    } else {
      final presence = ref.watch(presenceProvider(otherId!)).value;
      subtitle = presence == null ? null : context.l10n.presence(presence);
    }

    if (!_focused &&
        widget.focusMessageId != null &&
        messages is AsyncData<List<Message>>) {
      _focused = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _jumpTo(widget.focusMessageId!),
      );
    }

    ref.listen(chatMessagesProvider(widget.conversationId), (_, next) {
      if (next case AsyncData(:final value)) {
        _markReadIfNeeded(value);
      }
    });

    return Scaffold(
      backgroundColor: ChatColors.of(context).background,
      appBar: AppBar(
        titleSpacing: 0,
        actions: [
          if (!removed && conversation != null)
            IconButton(
              key: const Key('searchMessages'),
              tooltip: context.l10n.searchMessages,
              icon: const Icon(Icons.search),
              onPressed: () => _openSearch(conversation.isGroup),
            ),
          if (otherId != null)
            PopupMenuButton<String>(
              key: const Key('chatMenu'),
              onSelected: (v) => switch (v) {
                'block' => confirmAndBlock(
                  context,
                  ref,
                  uid: otherId,
                  name: title,
                ),
                'unblock' => unblock(context, ref, uid: otherId, name: title),
                _ => showReportSheet(
                  context,
                  ref,
                  targetUid: otherId,
                  targetName: title,
                  conversationId: widget.conversationId,
                ),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: iBlocked ? 'unblock' : 'block',
                  child: Text(
                    iBlocked ? context.l10n.unblock : context.l10n.block,
                  ),
                ),
                PopupMenuItem(
                  value: 'report',
                  child: Text(context.l10n.report),
                ),
              ],
            ),
        ],
        title: InkWell(
          key: const Key('chatTitle'),
          onTap: isGroup && !removed
              ? () =>
                    context.push('/conversation/${widget.conversationId}/info')
              : otherId != null
              ? () => context.push(
                  '/conversation/${widget.conversationId}/contact',
                )
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Row(
              children: [
                isGroup
                    ? GroupPhotoAvatar(
                        label: title,
                        photoPath: conversation?.photoPath,
                        radius: 18,
                      )
                    : otherId == null
                    ? Avatar(label: title, radius: 18)
                    : UserAvatar(uid: otherId, label: title, radius: 18),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, overflow: TextOverflow.ellipsis),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          key: const Key('chatSubtitle'),
                          style: typingLabel != null
                              ? Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontStyle: FontStyle.italic,
                                    )
                              : Theme.of(context).textTheme.labelSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (pinned.isNotEmpty && !removed)
            PinnedBanner(
              previews: [
                for (final p in pinned)
                  BlockPolicy.hides(
                        isGroup: isGroup,
                        senderId: p.senderId,
                        me: me,
                        blocked: blockedNow,
                      )
                      ? context.l10n.blockedMessage
                      : context.l10n.summary(p),
              ],
              index: _pinIndex,
              onTap: () {
                final target = pinned[_pinIndex % pinned.length].id;
                setState(() => _pinIndex = (_pinIndex + 1) % pinned.length);
                _jumpTo(target);
              },
              onUnpin: canPin
                  ? () => _setPinned(
                      conversation.pinnedMessageIds,
                      pinned[_pinIndex % pinned.length].id,
                      false,
                    )
                  : null,
            ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: switch (messages) {
                    AsyncData(:final value)
                        when value.isEmpty && uploads.isEmpty =>
                      Center(
                        child: Text(
                          context.l10n.noMessages,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    AsyncData(:final value) => ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: uploads.length + value.length,
                      itemBuilder: (context, index) {
                        if (index < uploads.length) {
                          final u = uploads[index];
                          final notifier = ref.read(
                            outgoingUploadsProvider(widget.conversationId)
                                .notifier,
                          );
                          return UploadBubble(
                            upload: u,
                            onRetry: () => notifier.retry(u.messageId),
                            onCancel: () => notifier.cancel(u.messageId),
                          );
                        }
                        final i = index - uploads.length;
                        final m = value[i];
                        final older = i + 1 < value.length
                            ? value[i + 1]
                            : null;
                        final showDay =
                            m.createdAt != null &&
                            (older?.createdAt == null ||
                                !isSameDay(older!.createdAt!, m.createdAt!));
                        final mine = m.senderId == me;
                        String? senderName;
                        if ((conversation?.isGroup ?? false) &&
                            !mine &&
                            (older?.senderId != m.senderId ||
                                older?.type == MessageType.system)) {
                          senderName = ref.watch(
                            displayNameProvider(m.senderId),
                          );
                        }
                        final isGroup = conversation?.isGroup ?? false;
                        final blocked =
                            ref.watch(blockedUidsProvider).value ??
                            const <String>{};
                        if (m.type == MessageType.system) {
                          final e = m.event;
                          String nameOf(String uid) =>
                              ref.watch(displayNameProvider(uid));
                          return Column(
                            children: [
                              if (showDay)
                                _DayChip(label: context.l10n.day(m.createdAt!)),
                              SystemLine(
                                key: Key('system_${m.id}'),
                                text: e == null
                                    ? context.l10n.groupUpdated
                                    : context.l10n.event(
                                        e,
                                        actor: m.senderId,
                                        actorName: nameOf(m.senderId),
                                        me: me,
                                        targetName: e.target == null
                                            ? null
                                            : nameOf(e.target!),
                                      ),
                              ),
                            ],
                          );
                        }
                        if (!_revealed.contains(m.id) &&
                            BlockPolicy.hides(
                              isGroup: isGroup,
                              senderId: m.senderId,
                              me: me,
                              blocked: blocked,
                            )) {
                          return Column(
                            children: [
                              if (showDay)
                                _DayChip(label: context.l10n.day(m.createdAt!)),
                              BlockedMessageBubble(
                                key: Key('blocked_${m.id}'),
                                onShow: () =>
                                    setState(() => _revealed.add(m.id)),
                              ),
                            ],
                          );
                        }
                        final reply = m.replyTo;
                        final quoted = reply == null
                            ? null
                            : value
                                  .where((x) => x.id == reply.messageId)
                                  .firstOrNull;
                        // In a group, reactions from people I blocked are left out like their
                        // messages; in a direct chat the block already stops new ones.
                        final reactionGroups = m.deletedForEveryone
                            ? const <ReactionGroup>[]
                            : ReactionPolicy.summarize(
                                m.reactions,
                                me: me,
                                hidden: blocked,
                              );
                        final row = Column(
                          children: [
                            if (showDay)
                              _DayChip(label: context.l10n.day(m.createdAt!)),
                            SwipeToReply(
                              key: Key('swipe_${m.id}'),
                              onReply: canSend && !m.deletedForEveryone
                                  ? () => _startReply(m)
                                  : null,
                              child: GestureDetector(
                                onLongPress: () => _onMessageLongPress(
                                  m,
                                  canReact: canSend,
                                  pins: canPin
                                      ? conversation.pinnedMessageIds
                                      : null,
                                  starred: removed
                                      ? null
                                      : starredIds.contains(m.id),
                                ),
                                child: MessageBubble(
                                  message: m,
                                  mine: mine,
                                  status: mine
                                      ? m.statusFor(
                                          MessageInfo.audience(
                                            m,
                                            others,
                                          ).map((o) => o.receipts),
                                        )
                                      : null,
                                  senderName: senderName,
                                  onImageTap: () => _openImage(m),
                                  starred: starredIds.contains(m.id),
                                  leading: isGroup && !mine
                                      ? (MessageRuns.lastOfRun(value, i)
                                            ? UserAvatar(
                                                key: Key('senderPhoto_${m.id}'),
                                                uid: m.senderId,
                                                label: ref.watch(
                                                  displayNameProvider(
                                                    m.senderId,
                                                  ),
                                                ),
                                                radius: 16,
                                              )
                                            : const SizedBox(width: 32))
                                      : null,
                                  onReplyTap: reply == null
                                      ? null
                                      : () => _jumpTo(reply.messageId),
                                  replyAuthor: reply == null
                                      ? null
                                      : reply.senderId == me
                                      ? context.l10n.you
                                      : ref.watch(
                                          displayNameProvider(reply.senderId),
                                        ),
                                  replyPlaceholder: reply == null
                                      ? null
                                      : (quoted?.deletedForEveryone ?? false)
                                      ? context.l10n.deletedMessage
                                      : BlockPolicy.hides(
                                          isGroup: isGroup,
                                          senderId: reply.senderId,
                                          me: me,
                                          blocked: blocked,
                                        )
                                      ? context.l10n.blockedMessage
                                      : null,
                                  replyText: quoted == null
                                      ? null
                                      : context.l10n.summary(quoted),
                                  mentionNames: [
                                    if (isGroup)
                                      for (final uid in m.mentions)
                                        // Anyone could write any uid there.
                                        if (conversation?.memberIds.contains(
                                              uid,
                                            ) ??
                                            false)
                                          ref.watch(displayNameProvider(uid)),
                                  ],
                                  myName: m.mentions.contains(me)
                                      ? ref.watch(displayNameProvider(me))
                                      : null,
                                ),
                              ),
                            ),
                            if (reactionGroups.isNotEmpty)
                              ReactionChips(
                                key: Key('reactions_${m.id}'),
                                groups: reactionGroups,
                                mine: mine,
                                onTap: () =>
                                    _showReactors(m, reactionGroups, canSend),
                              ),
                          ],
                        );
                        return AnimatedContainer(
                          key: _rowKeys.putIfAbsent(m.id, GlobalKey.new),
                          duration: const Duration(milliseconds: 300),
                          color: _highlighted == m.id
                              ? Theme.of(context).colorScheme.primary
                                    .withValues(alpha: 0.15)
                              : Colors.transparent,
                          child: row,
                        );
                      },
                    ),
                    AsyncError(:final error) => TryAgain(
                      key: const Key('retryMessages'),
                      message: context.l10n.failure(error),
                      onPressed: () => ref.invalidate(
                        chatMessagesProvider(widget.conversationId),
                      ),
                    ),
                    _ => const Center(child: CircularProgressIndicator()),
                  },
                ),
                if (_away)
                  PositionedDirectional(
                    end: 12,
                    bottom: 12,
                    child: _ToNewest(
                      count: _newSince(me),
                      onPressed: _toNewest,
                    ),
                  ),
              ],
            ),
          ),
          if (canSend && _recording)
            VoiceRecordBar(
              onDone: _sendVoice,
              onCancel: () => setState(() => _recording = false),
              onError: (msg) {
                setState(() => _recording = false);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(msg)));
              },
            )
          else if (canSend)
            MessageComposer(
              controller: _input,
              replyTo: _replyTo,
              replyText: switch (messages.value
                  ?.where((m) => m.id == _replyTo?.messageId)
                  .firstOrNull) {
                final m? => context.l10n.summary(m),
                null => null,
              },
              onCancelReply: () => setState(() => _replyTo = null),
              editing: _editing,
              onCancelEdit: _endEdit,
              focusNode: _inputFocus,
              onSend: _send,
              onAttach: _attach,
              onMic: () => setState(() => _recording = true),
              onChanged: typingSender?.onTextChanged,
              mentionable: isGroup
                  ? _mentionable(
                      members: members.map((m) => m.uid),
                      messages: messages.value ?? const [],
                      not: {me, ...blockedNow},
                    )
                  : const [],
              onMention: (uid, name) => _picked
                ..remove(uid)
                ..[uid] = name,
            )
          else if (iBlocked)
            _ClosedComposer(
              text: context.l10n.youBlocked(title),
              action: TextButton(
                key: const Key('unblockBanner'),
                onPressed: () =>
                    unblock(context, ref, uid: otherId, name: title),
                child: Text(context.l10n.unblock),
              ),
            )
          else if (failed)
            _ClosedComposer(
              text: context.l10n.failure(error),
              action: TextButton(
                key: const Key('retryChat'),
                onPressed: () =>
                    ref.invalidate(conversationProvider(widget.conversationId)),
                child: Text(context.l10n.tryAgain),
              ),
            )
          else if (removed)
            _ClosedComposer(
              text: Conversation.isDirectId(widget.conversationId)
                  ? context.l10n.chatUnavailable
                  : context.l10n.notMember,
            )
          else if (conversation != null)
            _ClosedComposer(text: context.l10n.onlyAdminsSend),
        ],
      ),
    );
  }
}

class _ClosedComposer extends StatelessWidget {
  const _ClosedComposer({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            key: const Key('closedComposer'),
            textAlign: TextAlign.center,
          ),
          ?action,
        ],
      ),
    ),
  );
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: SystemLine(text: label),
  );
}

/// Back to the newest message, with how many came in the meantime.
class _ToNewest extends StatelessWidget {
  const _ToNewest({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Badge.count(
    count: count,
    isLabelVisible: count > 0,
    backgroundColor: Theme.of(context).colorScheme.primary,
    textColor: Theme.of(context).colorScheme.onPrimary,
    child: FloatingActionButton.small(
      key: const Key('toNewest'),
      heroTag: null,
      tooltip: count > 0
          ? context.l10n.newMessages(count)
          : context.l10n.toNewest,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      onPressed: onPressed,
      child: const Icon(Icons.keyboard_arrow_down),
    ),
  );
}
