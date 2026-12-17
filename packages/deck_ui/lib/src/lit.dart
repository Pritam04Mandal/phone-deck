import 'package:flutter/widgets.dart';

/// Lit keys, dark. Values come from docs/design.md.
abstract final class Lit {
  static const background = Color(0xFF0A0B0D);
  static const surface = Color(0xFF1C1F25);
  static const raised = Color(0xFF2A2D34);
  static const text = Color(0xFFFFFFFF);
  static const muted = Color(0xFFB4BAC5);
  static const good = Color(0xFF2BE08A);
  static const bad = Color(0xFFFF8F85);
  static const radius = 22.0;

  static const failed = KeyColor(Color(0xFFFF3B30), Color(0xFF1E0200));

  static const _colors = {
    'blue': KeyColor(Color(0xFF1677FF), Color(0xFFFFFFFF)),
    'green': KeyColor(Color(0xFF10B26C), Color(0xFF04150D)),
    'orange': KeyColor(Color(0xFFFF8A00), Color(0xFF1F0F00)),
    'pink': KeyColor(Color(0xFFF0417C), Color(0xFF22030D)),
    'cyan': KeyColor(Color(0xFF19C5DB), Color(0xFF02181B)),
    'dark': KeyColor(raised, Color(0xFFFF7A6B), glows: false),
  };

  static KeyColor color(String name) => _colors[name] ?? _colors['blue']!;

  static TextStyle style(
    double size, {
    int weight = 500,
    Color color = text,
    double height = 1.25,
  }) => TextStyle(
    package: 'deck_ui',
    fontFamily: 'Outfit',
    fontSize: size,
    height: height,
    color: color,
    decoration: TextDecoration.none,
    fontWeight: FontWeight.values[weight ~/ 100 - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
  );
}

class KeyColor {
  const KeyColor(this.fill, this.ink, {this.glows = true});
  final Color fill;
  final Color ink;
  final bool glows;
}
