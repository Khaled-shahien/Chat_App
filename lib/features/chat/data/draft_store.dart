import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/drafts.dart';

/// Drafts of one account on this phone. They never leave it, and signing out removes them.
abstract final class DraftStore {
  static String _key(String uid) => 'drafts.$uid';

  static Future<Map<String, Draft>> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final stored = jsonDecode(prefs.getString(_key(uid)) ?? '{}');
      return {
        if (stored is Map)
          for (final e in stored.entries)
            e.key as String: ?Draft.fromMap(e.value),
      };
    } on FormatException {
      return {};
    }
  }

  static Future<void> save(String uid, Map<String, Draft> drafts) async {
    final prefs = await SharedPreferences.getInstance();
    if (drafts.isEmpty) {
      await prefs.remove(_key(uid));
    } else {
      await prefs.setString(
        _key(uid),
        jsonEncode({for (final e in drafts.entries) e.key: e.value.toMap()}),
      );
    }
  }
}
