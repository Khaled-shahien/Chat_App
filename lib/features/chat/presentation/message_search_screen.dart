import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../safety/domain/safety.dart';
import '../../safety/presentation/safety_providers.dart';
import '../domain/message.dart';
import '../domain/search.dart';
import 'chat_providers.dart';
import '../../../core/widgets/search_field.dart';
import '../../../l10n/l10n.dart';

/// Searches one chat. Pops with the id of the message the user picked.
class MessageSearchScreen extends ConsumerStatefulWidget {
  const MessageSearchScreen({
    super.key,
    required this.conversationId,
    required this.isGroup,
  });

  final String conversationId;
  final bool isGroup;

  @override
  ConsumerState<MessageSearchScreen> createState() =>
      _MessageSearchScreenState();
}

class _MessageSearchScreenState extends ConsumerState<MessageSearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  String _searched = '';
  bool _loading = false;
  Object? _error;
  List<Message> _results = const [];

  @override
  void initState() {
    super.initState();
    ref.read(messageSearchProvider).prepare(widget.conversationId);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _run(v));
  }

  Future<void> _run(String q) async {
    if (SearchPolicy.queryToken(q) == null) {
      setState(() {
        _searched = '';
        _results = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(messageSearchProvider)
          .search(widget.conversationId, q);
      // A newer query may have started while this one ran.
      if (!mounted || _query.text != q) return;
      setState(() {
        _results = r;
        _searched = q;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _query.text != q) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUidProvider);
    final blocked = ref.watch(blockedUidsProvider).value ?? const <String>{};
    final visible = [
      for (final m in _results)
        if (!BlockPolicy.hides(
          isGroup: widget.isGroup,
          senderId: m.senderId,
          me: me,
          blocked: blocked,
        ))
          m,
    ];
    final theme = Theme.of(context);

    final Widget body;
    if (_loading && _results.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(child: Text(context.l10n.failure(_error!)));
    } else if (_searched.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            context.l10n.searchHelp(SearchPolicy.minWordLength),
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      );
    } else if (visible.isEmpty) {
      body = Center(
        key: const Key('searchEmpty'),
        child: Text(context.l10n.noMessagesFound),
      );
    } else {
      body = ListView.separated(
        itemCount: visible.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final m = visible[i];
          final name = m.senderId == me
              ? context.l10n.you
              : ref.watch(displayNameProvider(m.senderId));
          return ListTile(
            key: Key('searchResult_${m.id}'),
            title: Text(name, style: theme.textTheme.labelLarge),
            subtitle: Text(
              context.l10n.summary(m),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Text(
              context.l10n.listTime(m.createdAt),
              style: theme.textTheme.labelSmall,
            ),
            onTap: () => Navigator.pop(context, m.id),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        actionsPadding: const EdgeInsetsDirectional.only(end: 16),
        actions: const [SizedBox.shrink()],
        title: SearchField(
          key: const Key('searchField'),
          controller: _query,
          autofocus: true,
          hint: context.l10n.searchMessages,
          onChanged: _onChanged,
          onSubmitted: (v) {
            _debounce?.cancel();
            _run(v);
          },
        ),
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: body,
    );
  }
}
