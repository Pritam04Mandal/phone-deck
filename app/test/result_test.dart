import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/connection.dart';
import 'package:phone_deck/src/models.dart';
import 'package:phone_deck/src/phone.dart';
import 'package:phone_deck/src/screens.dart';

class NoVault implements Vault {
  @override
  Future<Computer?> load() async => null;
  @override
  Future<void> save(Computer c) async {}
  @override
  Future<void> clear() async {}
}

const git = DeckButton('git', 'Git pull', 'git', 'pink');

Future<DeckConnection> online(
  WidgetTester t, {
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = DeckConnection(NoVault());
  await c.load();
  c
    ..computer = const Computer(
      port: 1,
      fingerprint: '',
      phone: '',
      key: '',
      name: 'PC',
    )
    ..deck = const Deck('PC', 'Windows', [
      DeckPage('Dev', [git]),
      DeckPage('Media', [DeckButton('next', 'Next', 'next', 'blue')]),
    ])
    ..online = true;
  c.results['git'] = c.last = PressResult(
    button: git,
    ok: false,
    line: 'Aborting',
    output: 'Updating\nerror: local changes\n${'long line ' * 20}\nAborting',
    took: const Duration(seconds: 2),
  );
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(text)),
      child: Directionality(textDirection: TextDirection.ltr, child: Home(c)),
    ),
  );
  return c;
}

void main() {
  testWidgets('swiping and tabs change the page', (t) async {
    await online(t);
    expect(find.text('Git pull'), findsOneWidget);
    await t.fling(find.byType(PageView), const Offset(-200, 0), 800);
    await t.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Git pull'), findsNothing);
    await t.tap(find.text('Dev'));
    await t.pumpAndSettle();
    expect(find.text('Git pull'), findsOneWidget);
  });

  testWidgets('the status line opens the result, and back closes it', (
    t,
  ) async {
    final c = await online(t);
    await t.tap(find.text('Git pull: Aborting'));
    await t.pump();
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('On PC, after 2 seconds'), findsOneWidget);
    expect(find.textContaining('error: local changes'), findsOneWidget);
    await t.tap(find.text('Back to buttons'));
    await t.pump();
    expect(c.shown, isNull);
    expect(find.byType(DeckKey), findsOneWidget);
  });

  for (final (size, text) in [
    (const Size(320, 560), 1.0),
    (const Size(390, 844), 2.0),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('the result fits $size at text size $text', (t) async {
      final c = await online(t, size: size, text: text);
      c.openResult('git');
      await t.pump();
      expect(find.text('Run again'), findsOneWidget);
    });
  }

  test('durations read well', () {
    String after(int ms) => PressResult(
      button: git,
      ok: true,
      line: '',
      output: '',
      took: Duration(milliseconds: ms),
    ).after;
    expect(after(300), 'after less than a second');
    expect(after(1200), 'after 1 second');
    expect(after(59600), 'after 1 minute');
    expect(after(130000), 'after 2 minutes');
  });
}
