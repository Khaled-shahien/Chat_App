import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/section_title.dart';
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

  Widget _person(Profile p) => ListTile(
    key: Key('person_${p.uid}'),
    leading: UserAvatar.of(p),
    title: Text(p.displayName),
    subtitle: Text(usernameTag(p.username)),
    onTap: () => _open(p),
  );

  @override
  Widget build(BuildContext context) {
    final known = ref.watch(knownPeopleProvider);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: SearchField(
            key: const Key('userSearch'),
            hint: context.l10n.searchPeopleHint,
            onChanged: _onChanged,
          ),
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
                if (known.isEmpty)
                  _Hint(text: context.l10n.typeToFind)
                else
                  SectionTitle(context.l10n.peopleYouKnow),
                for (final uid in known)
                  if (ref.watch(profileProvider(uid)).value case final p?)
                    _person(p),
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
                  itemBuilder: (_, i) => _person(people[i]),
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
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}
