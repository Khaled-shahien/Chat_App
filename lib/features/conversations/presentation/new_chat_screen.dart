import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import 'conversation_providers.dart';
import '../../../l10n/l10n.dart';

/// Finds users by username or display name and opens a direct chat.
class NewChatScreen extends ConsumerStatefulWidget {
  const NewChatScreen({super.key});

  @override
  ConsumerState<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends ConsumerState<NewChatScreen> {
  Timer? _debounce;
  String _query = '';
  Future<List<Profile>>? _results;
  bool _opening = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        _query = q.trim();
        _results = _query.length < 2
            ? null
            : ref
                  .read(profileRepositoryProvider)
                  .search(_query, excludeUid: ref.read(currentUidProvider));
      });
    });
  }

  Future<void> _open(Profile p) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final id = await ref
          .read(conversationRepositoryProvider)
          .openDirect(me: ref.read(currentUidProvider), other: p.uid);
      if (mounted) context.pushReplacement('/conversation/$id');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.failure(e))));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('userSearch'),
          autofocus: true,
          decoration: InputDecoration(
            hintText: context.l10n.searchPeopleHint,
            border: InputBorder.none,
          ),
          onChanged: _onChanged,
        ),
        bottom: _opening
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: _results == null
          ? ListView(
              children: [
                ListTile(
                  key: const Key('newGroupTile'),
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: Icon(
                      Icons.group_add,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                  title: Text(context.l10n.newGroup),
                  onTap: () => context.pushReplacement('/new-group'),
                ),
                _Hint(text: context.l10n.typeToFind),
              ],
            )
          : FutureBuilder<List<Profile>>(
              future: _results,
              builder: (context, snap) {
                if (snap.hasError) {
                  return _Hint(text: context.l10n.failure(snap.error!));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final people = snap.data!;
                if (people.isEmpty) {
                  return _Hint(text: context.l10n.nobodyFoundFor(_query));
                }
                return ListView.builder(
                  itemCount: people.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: UserAvatar.of(people[i]),
                    title: Text(people[i].displayName),
                    subtitle: Text('@${people[i].username}'),
                    onTap: () => _open(people[i]),
                  ),
                );
              },
            ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.outline),
      ),
    ),
  );
}
