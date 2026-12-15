import 'package:flutter/material.dart';

/// Round avatar with the user's initials ("Arjun R." → "AR"), as on the wireframes.
class InitialsAvatar extends StatelessWidget {
  /// Creates an avatar for [name].
  const InitialsAvatar({super.key, required this.name, this.radius = 22});

  /// The name the initials come from.
  final String name;
  /// The size of the circle, in logical pixels.
  final double radius;

  /// The first letters of the first and last word in [name], or "?" when it is empty.
  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        child: Text(initialsOf(name), style: TextStyle(fontWeight: FontWeight.w700, fontSize: radius * 0.7)),
      ),
    );
  }
}
