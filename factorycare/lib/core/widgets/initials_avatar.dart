// P-16.2 – Kayıt türü, kart ve rozet
import 'package:flutter/material.dart';

import '../text/turkish.dart';

/// Round avatar with up to two initials; no photos (the app stores none).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.radius = 22});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final initials = [
      if (words.isNotEmpty) words.first.characters.first,
      if (words.length > 1) words.last.characters.first,
    ].join();
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        child: Text(
          turkishUpper(initials),
          style: TextStyle(fontSize: radius * 0.7, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
