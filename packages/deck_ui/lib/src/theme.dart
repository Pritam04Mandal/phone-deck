import 'package:flutter/widgets.dart';

enum Look {
  lit('Lit keys'),
  blocks('Colour blocks');

  const Look(this.label);
  final String label;
}

/// A surface and what is drawn on it.
class Paint2 {
  const Paint2(this.fill, this.ink);
  final Color fill;
  final Color ink;
}

/// How one key is coloured. [glow] is null when it does not glow.
class KeyLook {
  const KeyLook(this.fill, this.ink, {Color? icon, this.glow})
    : icon = icon ?? ink;
  final Color fill;
  final Color ink;
  final Color icon;
  final Color? glow;
}

/// All colours, sizes and fonts of a theme. Values come from docs/design.md and design/source.
class DeckTheme {
  const DeckTheme._({
    required this.look,
    required this.brightness,
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.main,
    required this.good,
    required this.bad,
    required this.radius,
    required this.gap,
    required this.track,
    required this.tabOff,
    required this.raised,
    required this.dashes,
    required this.output,
    required this.done,
    required this.waiting,
    required this.alarm,
    required this.worked,
    required this.picture,
    required this.status,
    required this.toggle,
    required this.themeTile,
    required this.hot,
    required this.lift,
    required this._keys,
  });

  final Look look;
  final Brightness brightness;
  final Color background, surface, text, muted;
  final Paint2 main; // the main button, and the chosen tab
  final Color good, bad;
  final double radius, gap;
  final Color track, tabOff; // behind the tabs
  final Color raised, dashes, output;
  final Paint2 done; // a finished step
  final Paint2 waiting; // waiting for the cable
  final Paint2 alarm; // failed or offline
  final Paint2 worked, picture, status, toggle, themeTile;
  final KeyLook hot; // failed, or waiting for a second tap
  final BoxShadow lift;
  final Map<String, KeyLook> _keys;

  bool get lit => look == Look.lit;
  bool get dark => brightness == Brightness.dark;

  /// An unknown colour name looks like blue.
  KeyLook key(String name) => _keys[name] ?? _keys['blue']!;

  TextStyle style(
    double size, {
    int weight = 500,
    Color? color,
    double height = 1.25,
    double? spacing,
  }) => TextStyle(
    package: 'deck_ui',
    fontFamily: lit ? 'Outfit' : 'BricolageGrotesque',
    fontSize: size,
    height: height,
    letterSpacing: spacing,
    color: color ?? text,
    decoration: TextDecoration.none,
    fontWeight: FontWeight.values[weight ~/ 100 - 1],
    fontVariations: [
      FontVariation('wght', weight.toDouble()),
      if (!lit) FontVariation('opsz', size.clamp(12, 96)),
    ],
  );

  static DeckTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DeckThemeScope>()!.theme;

  static DeckTheme pick(Look look, Brightness brightness) =>
      switch ((look, brightness)) {
        (Look.lit, Brightness.dark) => litDark,
        (Look.lit, Brightness.light) => litLight,
        (Look.blocks, Brightness.dark) => blocksDark,
        (Look.blocks, Brightness.light) => blocksLight,
      };

  static const litDark = DeckTheme._(
    look: Look.lit,
    brightness: Brightness.dark,
    background: Color(0xFF0A0B0D),
    surface: Color(0xFF1C1F25),
    text: _white,
    muted: Color(0xFFB4BAC5),
    main: Paint2(_white, Color(0xFF0A0B0D)),
    good: Color(0xFF2BE08A),
    bad: Color(0xFFFF8F85),
    radius: 22,
    gap: 12,
    track: Color(0xFF1C1F25),
    tabOff: Color(0xFFB4BAC5),
    raised: Color(0xFF2A2D34),
    dashes: Color(0xFF5B616C),
    output: Color(0xFF15181D),
    done: _litDone,
    waiting: Paint2(Color(0xFF1C1F25), _white),
    alarm: Paint2(Color(0xFF1C1F25), Color(0xFFFF8F85)),
    worked: Paint2(Color(0xFF1C1F25), _white),
    picture: Paint2(Color(0xFF1C1F25), _white),
    status: Paint2(Color(0xFF1C1F25), _white),
    toggle: Paint2(Color(0xFF2BE08A), Color(0xFF0A0B0D)),
    themeTile: _litPink,
    hot: _litHot,
    lift: _litLift,
    keys: _litKeys,
  );

  static const litLight = DeckTheme._(
    look: Look.lit,
    brightness: Brightness.light,
    background: Color(0xFFE9ECF1),
    surface: _white,
    text: _black,
    muted: Color(0xFF4A4E57),
    main: Paint2(_black, _white),
    good: Color(0xFF0B6B3F),
    bad: Color(0xFFB3172F),
    radius: 22,
    gap: 12,
    track: _white,
    tabOff: Color(0xFF4A4E57),
    raised: Color(0xFFD8DCE4),
    dashes: Color(0xFF8A91A0),
    output: Color(0xFF15181D),
    done: _litDone,
    waiting: Paint2(_white, _black),
    alarm: Paint2(_white, Color(0xFFB3172F)),
    worked: Paint2(_white, _black),
    picture: Paint2(_white, _black),
    status: Paint2(_white, _black),
    toggle: Paint2(Color(0xFF0E8A55), _white),
    themeTile: _litPink,
    hot: _litHot,
    lift: _blocksLift,
    keys: _litKeys,
  );

  static const blocksLight = DeckTheme._(
    look: Look.blocks,
    brightness: Brightness.light,
    background: Color(0xFFE4E7EC),
    surface: _white,
    text: _black,
    muted: Color(0xFF4A4E57),
    main: Paint2(_black, _white),
    good: Color(0xFF0B6B3F),
    bad: Color(0xFFB3172F),
    radius: 26,
    gap: 10,
    track: Color(0xFFD3D7DF),
    tabOff: Color(0xFF44474F),
    raised: Color(0xFFD3D7DF),
    dashes: Color(0xFF8A91A0),
    output: _black,
    done: _lime,
    waiting: _yellow,
    alarm: _orange,
    worked: _lime,
    picture: _indigo,
    status: Paint2(_black, _white),
    toggle: Paint2(_black, _white),
    themeTile: _orange,
    hot: KeyLook(Color(0xFF8E0F36), _white),
    lift: _blocksLift,
    keys: {
      'blue': KeyLook(_white, _black, icon: Color(0xFF1D5FE0)),
      'green': KeyLook(_white, _black, icon: Color(0xFF0B7A48)),
      'orange': KeyLook(_white, _black, icon: Color(0xFFB84A00)),
      'pink': KeyLook(_white, _black, icon: Color(0xFFC2185B)),
      'cyan': KeyLook(_white, _black, icon: Color(0xFF00728A)),
      'dark': KeyLook(Color(0xFFFFD3DE), Color(0xFF8E0F36)),
    },
  );

  static const blocksDark = DeckTheme._(
    look: Look.blocks,
    brightness: Brightness.dark,
    background: Color(0xFF101216),
    surface: _blockDark,
    text: _white,
    muted: Color(0xFFB4BAC5),
    main: Paint2(_white, _black),
    good: Color(0xFFBDEB4B),
    bad: Color(0xFFFF9DB5),
    radius: 26,
    gap: 10,
    track: _blockDark,
    tabOff: Color(0xFFB4BAC5),
    raised: Color(0xFF3A3F49),
    dashes: Color(0xFF5B616C),
    output: Color(0xFF1D2027),
    done: _lime,
    waiting: _yellow,
    alarm: _orange,
    worked: _lime,
    picture: _indigo,
    status: Paint2(_blockDark, _white),
    toggle: Paint2(Color(0xFFBDEB4B), _black),
    themeTile: _orange,
    hot: KeyLook(Color(0xFFFFB3C4), Color(0xFF3A0A18)),
    lift: _litLift,
    keys: {
      'blue': KeyLook(_blockDark, _white, icon: Color(0xFF7FA8FF)),
      'green': KeyLook(_blockDark, _white, icon: Color(0xFF4FD69C)),
      'orange': KeyLook(_blockDark, _white, icon: Color(0xFFFFB25C)),
      'pink': KeyLook(_blockDark, _white, icon: Color(0xFFFF8DB6)),
      'cyan': KeyLook(_blockDark, _white, icon: Color(0xFF5ADCEC)),
      'dark': KeyLook(Color(0xFF4A1626), Color(0xFFFFB3C4)),
    },
  );

  /// The window on the computer. Its keys are the ones of Lit keys.
  static const deskDark = DeckTheme._(
    look: Look.lit,
    brightness: Brightness.dark,
    background: Color(0xFF0F1115),
    surface: Color(0xFF1A1D23),
    text: _white,
    muted: Color(0xFFB4BAC5),
    main: Paint2(_white, Color(0xFF0A0B0D)),
    good: Color(0xFF2BE08A),
    bad: Color(0xFFFF8F85),
    radius: 26,
    gap: 16,
    track: Color(0xFF262A32),
    tabOff: _white,
    raised: Color(0xFF262A32),
    dashes: Color(0xFF343841),
    output: Color(0xFF0A0B0D),
    done: _litDone,
    waiting: Paint2(Color(0xFF262A32), _white),
    alarm: Paint2(Color(0xFFFFB020), Color(0xFF1F0F00)),
    worked: Paint2(Color(0xFF262A32), _white),
    picture: Paint2(Color(0xFF262A32), _white),
    status: Paint2(Color(0xFF262A32), _white),
    toggle: Paint2(Color(0xFF2BE08A), Color(0xFF0A0B0D)),
    themeTile: _litPink,
    hot: _litHot,
    lift: _litLift,
    keys: _deskKeys,
  );

  static const deskLight = DeckTheme._(
    look: Look.lit,
    brightness: Brightness.light,
    background: Color(0xFFE9ECF1),
    surface: _white,
    text: _black,
    muted: Color(0xFF4A4E57),
    main: Paint2(_black, _white),
    good: Color(0xFF0B6B3F),
    bad: Color(0xFFB3172F),
    radius: 26,
    gap: 16,
    track: Color(0xFFD8DDE6),
    tabOff: _black,
    raised: Color(0xFFD8DDE6),
    dashes: Color(0xFFC9CED8),
    output: Color(0xFF0A0B0D),
    done: _litDone,
    waiting: Paint2(Color(0xFFD8DDE6), _black),
    alarm: Paint2(Color(0xFFFFB020), Color(0xFF1F0F00)),
    worked: Paint2(Color(0xFFD8DDE6), _black),
    picture: Paint2(Color(0xFFD8DDE6), _black),
    status: Paint2(Color(0xFFD8DDE6), _black),
    toggle: Paint2(Color(0xFF2BE08A), Color(0xFF0A0B0D)),
    themeTile: _litPink,
    hot: _litHot,
    lift: _blocksLift,
    keys: _deskKeys,
  );

  static const _deskKeys = {
    ..._brightKeys,
    'dark': KeyLook(Color(0xFF3A3F49), Color(0xFFFF9A8E)),
  };

  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF14151A);
  static const _blockDark = Color(0xFF23262D);
  static const _yellow = Paint2(Color(0xFFFFC933), _black);
  static const _orange = Paint2(Color(0xFFFF5C38), Color(0xFF1D0500));
  static const _lime = Paint2(Color(0xFFBDEB4B), _black);
  static const _indigo = Paint2(Color(0xFF2B46E5), _white);
  static const _litDone = Paint2(Color(0xFF10B26C), Color(0xFF04150D));
  static const _litPink = Paint2(Color(0xFFF0417C), Color(0xFF22030D));
  static const _litLift = BoxShadow(
    color: Color(0xBF000000),
    blurRadius: 44,
    offset: Offset(0, 22),
  );
  static const _blocksLift = BoxShadow(
    color: Color(0x4714151A),
    blurRadius: 34,
    offset: Offset(0, 18),
  );
  static const _litHot = KeyLook(
    Color(0xFFFF3B30),
    Color(0xFF1E0200),
    glow: Color(0x99FF3B30),
  );
  static const _litKeys = {
    ..._brightKeys,
    'dark': KeyLook(Color(0xFF2A2D34), Color(0xFFFF7A6B)),
  };
  static const _brightKeys = {
    'blue': KeyLook(Color(0xFF1677FF), _white, glow: Color(0x801677FF)),
    'green': KeyLook(
      Color(0xFF10B26C),
      Color(0xFF04150D),
      glow: Color(0x7310B26C),
    ),
    'orange': KeyLook(
      Color(0xFFFF8A00),
      Color(0xFF1F0F00),
      glow: Color(0x73FF8A00),
    ),
    'pink': KeyLook(
      Color(0xFFF0417C),
      Color(0xFF22030D),
      glow: Color(0x73F0417C),
    ),
    'cyan': KeyLook(
      Color(0xFF19C5DB),
      Color(0xFF02181B),
      glow: Color(0x6B19C5DB),
    ),
  };
}

/// Hands the theme to everything below it.
class DeckThemeScope extends InheritedWidget {
  const DeckThemeScope({super.key, required this.theme, required super.child});
  final DeckTheme theme;

  @override
  bool updateShouldNotify(DeckThemeScope old) => theme != old.theme;
}
