import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/connection.dart';
import 'package:phone_deck/src/models.dart';
import 'package:phone_deck/src/phone.dart';
import 'package:phone_deck/src/screens.dart';
import 'package:phone_deck/src/settings.dart';

class NoVault implements Vault {
  @override
  Future<Computer?> load() async => null;
  @override
  Future<void> save(Computer c) async {}
  @override
  Future<void> clear() async {}
}

const allThemes = [
  DeckTheme.litDark,
  DeckTheme.litLight,
  DeckTheme.blocksLight,
  DeckTheme.blocksDark,
];

String nameOf(DeckTheme t) => '${t.look.name}-${t.brightness.name}';

const git = DeckButton('git', 'Git pull', 'git', 'pink');
const deck = Deck('PC', 'Windows', [
  DeckPage('Dev', [
    DeckButton('code', 'VS Code', 'code', 'blue'),
    DeckButton('term', 'Terminal', 'terminal', 'green'),
    DeckButton('web', 'Browser', 'globe', 'orange'),
    git,
    DeckButton('shot', 'Screenshot', 'screenshot', 'cyan'),
    DeckButton('api', 'Restart API', 'restart', 'dark'),
  ]),
  DeckPage('Media', [DeckButton('next', 'Next', 'next', 'blue')]),
]);

const computer = Computer(
  port: 1,
  fingerprint: '',
  phone: '',
  key: '',
  name: 'PC',
);

const failed = PressResult(
  button: git,
  ok: false,
  line: 'Aborting',
  output:
      'Updating 4f1c2ab..9d03e71\nerror: Your local changes to the following files would be '
      'overwritten by merge:\n  src/app.module.ts\nAborting',
  took: Duration(seconds: 2),
);

/// A connection that looks online, without a computer.
Future<DeckConnection> online() async {
  final c = DeckConnection(NoVault());
  await c.load();
  return c
    ..computer = computer
    ..deck = deck
    ..online = true;
}

Future<void> show(
  WidgetTester t,
  DeckConnection c,
  Settings s, {
  Size size = const Size(390, 844),
  double text = 1,
  bool still = false,
  DeckTheme theme = DeckTheme.litDark,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(text),
        disableAnimations: still,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: ThemeFade(theme: theme, child: Home(c, s)),
      ),
    ),
  );
}

/// Tests draw boxes instead of letters unless the fonts are loaded.
Future<void> loadFonts() async {
  for (final (family, file) in const [
    ('packages/deck_ui/Outfit', 'Outfit.ttf'),
    ('packages/deck_ui/BricolageGrotesque', 'BricolageGrotesque.ttf'),
  ]) {
    final font = FontLoader(family)
      ..addFont(rootBundle.load('packages/deck_ui/fonts/$file'));
    await font.load();
  }
}
