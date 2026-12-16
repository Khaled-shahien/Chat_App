import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';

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
      if (widget.maxSelected != null && next.length >= widget.maxSelected!) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You can add up to ${widget.maxSelected} people.'),
          ),
        );
        return;
      }
      next[p.uid] = p;
    }
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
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
                      deleteButtonTooltipMessage: 'Remove ${p.displayName}',
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            key: const Key('pickerSearch'),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search by username or name',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: _onChanged,
          ),
        ),
        Expanded(
          child: _results == null
              ? Center(
                  child: Text(
                    'Type at least 2 characters.',
                    style: TextStyle(color: outline),
                  ),
                )
              : FutureBuilder<List<Profile>>(
                  future: _results,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(child: Text(describeFailure(snap.error!)));
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final people = snap.data!;
                    if (people.isEmpty) {
                      return Center(
                        child: Text(
                          'No one found for "$_query".',
                          style: TextStyle(color: outline),
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: people.length,
                      itemBuilder: (_, i) {
                        final p = people[i];
                        final already = widget.exclude.contains(p.uid);
                        return CheckboxListTile(
                          value: already || widget.selected.containsKey(p.uid),
                          onChanged: already ? null : (_) => _toggle(p),
                          secondary: UserAvatar.of(p),
                          title: Text(p.displayName),
                          subtitle: Text(
                            already ? 'Already in the group' : '@${p.username}',
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
