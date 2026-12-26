import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/draft_store.dart';
import '../domain/drafts.dart';

/// My drafts by conversation id.
class Drafts extends Notifier<Map<String, Draft>> {
  /// Changed before the stored ones were read; what is stored for them is old.
  final _touched = <String>{};
  late String _uid;
  bool _loaded = false;

  /// The last step of reading and writing the store. They run one after the other, so an
  /// older state is never written over a newer one.
  Future<void> _store = Future.value();

  @override
  Map<String, Draft> build() {
    _uid = ref.watch(currentUidProvider);
    _touched.clear();
    _loaded = false;
    _store = _load(_uid);
    return const {};
  }

  Future<void> _load(String uid) async {
    final stored = await DraftStore.load(uid)
        .catchError((Object _) => <String, Draft>{});
    if (!ref.mounted || uid != _uid) return;
    _loaded = true;
    if (stored.isEmpty) return;
    state = {
      for (final e in stored.entries)
        if (!_touched.contains(e.key)) e.key: e.value,
      ...state,
    };
  }

  /// Keeps [draft] for a chat, or forgets it when there is nothing in it.
  void keep(String conversationId, Draft draft) {
    // A chat that closes because I was signed out leaves nothing behind.
    if (!ref.mounted || ref.read(authStateProvider).value?.uid != _uid) return;
    final empty = draft.text.trim().isEmpty;
    _touched.add(conversationId);
    final same = empty
        ? !state.containsKey(conversationId)
        : state[conversationId] == draft;
    if (same && _loaded) return;
    if (!same) {
      state = {
        for (final e in state.entries)
          if (e.key != conversationId) e.key: e.value,
        if (!empty) conversationId: draft,
      };
    }
    _save();
  }

  /// Before signing out: the next person on this phone must not find them.
  Future<void> forgetAll() async {
    // Also those that are still being read.
    await _store;
    if (!ref.mounted) return;
    state = const {};
    _save();
    await _store;
  }

  void _save() {
    final uid = _uid;
    _store = _store
        .then((_) async {
          if (ref.mounted && uid == _uid) await DraftStore.save(uid, state);
        })
        .catchError((Object _) {});
  }
}

final draftsProvider = NotifierProvider<Drafts, Map<String, Draft>>(Drafts.new);
