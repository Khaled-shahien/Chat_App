import 'package:flutter/material.dart';

import '../chat_colors.dart';

/// Initials (or group icon) avatar; `PhotoAvatar` and `UserAvatar` fall back to it.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.label,
    this.radius = 24,
    this.group = false,
  });

  final String label;
  final double radius;
  final bool group;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: ChatColors.avatars[ChatColors.indexFor(label)],
        child: group
            ? Icon(Icons.group, size: radius, color: Colors.white)
            : Text(
                _initials(label),
                // Part of a picture of a fixed size: it does not grow with the text.
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: radius * 0.7,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  static String _initials(String s) {
    final parts = s
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2);
    final out = parts
        .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
        .join();
    return out.isEmpty ? '?' : out;
  }
}
