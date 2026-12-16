import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import 'conversation_providers.dart';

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
            .showSnackBar(SnackBar(content: Text(describeFailure(e))));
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
          decoration: const InputDecoration(
            hintText: 'Search by username or name',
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
                  title: const Text('New group'),
                  onTap: () => context.pushReplacement('/new-group'),
                ),
                const _Hint(
                  text: 'Or type at least 2 characters to find someone.',
                ),
              ],
            )
          : FutureBuilder<List<Profile>>(
              future: _results,
              builder: (context, snap) {
                if (snap.hasError) {
                  return _Hint(text: describeFailure(snap.error!));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final people = snap.data!;
                if (people.isEmpty) {
                  return _Hint(text: 'No one found for "$_query".');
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
