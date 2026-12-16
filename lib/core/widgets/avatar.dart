import 'package:flutter/material.dart';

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
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      scheme.primaryContainer,
      scheme.secondaryContainer,
      scheme.tertiaryContainer,
    ];
    final bg = palette[label.hashCode.abs() % palette.length];
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: bg,
        child: group
            ? Icon(Icons.group, size: radius, color: scheme.onPrimaryContainer)
            : Text(
                _initials(label),
                style: TextStyle(
                  fontSize: radius * 0.7,
                  fontWeight: FontWeight.w600,
                  color: scheme.onPrimaryContainer,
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
