import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/section_title.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../conversations/presentation/conversation_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../../l10n/l10n.dart';

/// Search-and-select list of people. Selected people show as removable chips on top.
class UserPicker extends ConsumerStatefulWidget {
  const UserPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.exclude = const {},
    this.maxSelected,
  });

  final Map<String, Profile> selected;
  final ValueChanged<Map<String, Profile>> onChanged;

  /// Uids that can't be picked (e.g. current members).
  final Set<String> exclude;
  final int? maxSelected;

  @override
  ConsumerState<UserPicker> createState() => _UserPickerState();
}

class _UserPickerState extends ConsumerState<UserPicker> {
  Timer? _debounce;
  String _query = '';
  Future<List<Profile>>? _results;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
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

  void _toggle(Profile p) {
    final next = {...widget.selected};
    if (next.remove(p.uid) == null) {
      final most = widget.maxSelected;
      if (most != null && next.length >= most) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.youCanAddUpTo(most))),
        );
        return;
      }
      next[p.uid] = p;
    }
    widget.onChanged(next);
  }

  Widget _person(Profile p) {
    final already = widget.exclude.contains(p.uid);
    return CheckboxListTile(
      key: Key('pick_${p.uid}'),
      value: already || widget.selected.containsKey(p.uid),
      onChanged: already ? null : (_) => _toggle(p),
      secondary: UserAvatar.of(p),
      title: Text(p.displayName),
      subtitle: Text(
        already ? context.l10n.alreadyInGroup : usernameTag(p.username),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final known = [
      for (final uid in ref.watch(knownPeopleProvider))
        if (!widget.exclude.contains(uid)) uid,
    ];
    final quiet = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      children: [
        if (widget.selected.isNotEmpty)
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final p in widget.selected.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: InputChip(
                      avatar: UserAvatar.of(p, radius: 12),
                      label: Text(p.displayName),
                      onDeleted: () => _toggle(p),
                      deleteButtonTooltipMessage: context.l10n.removeName(
                        p.displayName,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            key: const Key('pickerSearch'),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.l10n.searchPeopleHint,
              isDense: true,
            ),
            onChanged: _onChanged,
          ),
        ),
        Expanded(
          child: _results == null
              ? known.isEmpty
                    ? Center(
                        child: Text(
                          context.l10n.typeTwoCharacters,
                          style: TextStyle(color: quiet),
                        ),
                      )
                    : ListView(
                        children: [
                          SectionTitle(context.l10n.peopleYouKnow),
                          for (final uid in known)
                            if (ref.watch(profileProvider(uid)).value
                                case final p?)
                              _person(p),
                        ],
                      )
              : FutureBuilder<List<Profile>>(
                  future: _results,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(
                        child: Text(context.l10n.failure(snap.error!)),
                      );
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final people = snap.data!;
                    if (people.isEmpty) {
                      return Center(
                        child: Text(
                          context.l10n.nobodyFoundFor(_query),
                          style: TextStyle(color: quiet),
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: people.length,
                      itemBuilder: (_, i) => _person(people[i]),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
