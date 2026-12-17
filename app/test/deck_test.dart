import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/models.dart';
import 'package:phone_deck/src/settings.dart';

import 'helpers.dart';

void main() {
  testWidgets('swiping and tabs change the page', (t) async {
    final c = await online();
    await show(t, c, Settings());
    expect(find.text('Git pull'), findsOneWidget);
    await t.drag(find.byType(SwipePages), const Offset(-50, 0));
    await t.pumpAndSettle();
    expect(find.text('Next'), findsNothing, reason: 'too short a swipe');
    await t.drag(find.byType(SwipePages), const Offset(-120, 0));
    await t.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Git pull'), findsNothing);
    await t.drag(find.byType(SwipePages), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget, reason: 'there is no third page');
    await t.tap(find.text('Dev'));
    await t.pumpAndSettle();
    expect(find.text('Git pull'), findsOneWidget);
  });

  testWidgets('the status line opens the result, and back closes it', (
    t,
  ) async {
    final c = await online();
    c.results['git'] = c.last = failed;
    await show(t, c, Settings());
    await t.pumpAndSettle();
    await t.tap(find.text('Git pull: Aborting'));
    await t.pumpAndSettle();
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('On PC, after 2 seconds'), findsOneWidget);
    expect(find.textContaining('error: Your local'), findsOneWidget);
    await t.tap(find.text('Back to buttons'));
    await t.pumpAndSettle();
    expect(c.shown, isNull);
    expect(find.byType(DeckKey), findsNWidgets(6));
  });

  testWidgets('holding a key moves it, and a press does not', (t) async {
    for (final still in [false, true]) {
      final c = await online();
      await show(t, c, Settings(), still: still);
      List<String> order() => [for (final b in c.deck!.pages[0].buttons) b.id];
      await t.pumpAndSettle();
      final finger = await t.startGesture(t.getCenter(find.text('VS Code')));
      await t.pump(Motion.hold + const Duration(milliseconds: 20));
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(40, 0));
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('Drag to move'), findsOneWidget);
      await finger.up();
      await t.pumpAndSettle(const Duration(milliseconds: 300));
      expect(order(), ['term', 'web', 'code', 'git', 'shot', 'api']);
      final (code, web) = (
        t.getCenter(find.text('VS Code')),
        t.getCenter(find.text('Browser')),
      );
      expect(code.dx, greaterThan(web.dx));
      expect(
        c.keyState('code'),
        KeyState.idle,
        reason: 'moving is not a press',
      );
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a lost connection dims the keys, and they cannot be pressed', (
    t,
  ) async {
    final c = await online();
    c
      ..online = false
      ..waiting = true;
    await show(t, c, Settings());
    await t.pumpAndSettle();
    expect(find.text('Connecting'), findsOneWidget);
    await t.tap(find.text('Git pull'));
    await t.pumpAndSettle();
    expect(c.keyState('git'), KeyState.idle);
  });

  testWidgets('settings are saved, and themes keep the open screen', (t) async {
    final saved = <String, Object>{};
    final s = Settings(save: (k, v) => saved[k] = v);
    final c = await online();
    Future<void> again() =>
        show(t, c, s, theme: s.theme(Brightness.dark)).then((_) async {
          await t.pumpAndSettle();
        });
    await again();
    await t.tap(find.bySemanticsLabel('Settings'));
    await again();
    await t.tap(find.text('Keep screen on'));
    await t.tap(find.text('Vibrate on press'));
    await t.tap(find.text('Theme'));
    await again();
    await t.tap(find.text('Colour blocks'));
    await t.tap(find.text('Light'));
    await again();
    expect(
      find.text('System follows your phone. Your buttons stay the same.'),
      findsOneWidget,
    );
    expect(saved, {
      'awake': false,
      'vibrate': false,
      'look': 'blocks',
      'mode': 'light',
    });
    final next = Settings(saved: saved);
    expect(next.theme(Brightness.dark), DeckTheme.blocksLight);
    expect(next.awake, isFalse);
    expect(Settings().theme(Brightness.light), DeckTheme.litLight);
    expect(Settings().theme(Brightness.dark), DeckTheme.litDark);
    expect(Settings(saved: {'look': 'gone'}).look, Look.lit);
    await t.tap(find.text('Done'));
    await again();
    expect(s.panel, Panel.settings);
    Buzz.on = true;
  });

  testWidgets('nothing moves by itself when the deck is idle', (t) async {
    await show(t, await online(), Settings());
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('live tiles show a change at once, then follow the computer', (
    t,
  ) async {
    for (final theme in allThemes) {
      final c = await online(live: sample);
      await show(t, c, Settings(), theme: theme, still: true);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('Mic live'));
      await t.pump();
      expect(find.text('Mic muted'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Pause'));
      await t.pump();
      expect(c.live!.song!.playing, isFalse);

      final box = t.getRect(find.byType(VolumeTile));
      final upright = box.height > box.width;
      final finger = await t.startGesture(box.center);
      expect(c.live!.volume, closeTo(50, 1));
      await finger.moveTo(upright ? box.topCenter : box.centerRight);
      await t.pump();
      expect(c.live!.volume, 100);
      await finger.cancel();
      await t.pump();
      expect(c.live!.volume, 62, reason: 'Android took the touch');

      await t.pump(const Duration(seconds: 2));
      expect(c.live!.micMuted, isFalse, reason: 'the computer never agreed');
      expect(c.live!.song!.playing, isTrue);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'the record only turns while music plays, and never without motion',
    (t) async {
      for (final theme in [DeckTheme.litDark, DeckTheme.blocksLight]) {
        for (final (playing, still) in [
          (true, false),
          (false, false),
          (true, true),
        ]) {
          final c = await online(live: sample.but(playing: playing));
          await show(t, c, Settings(), theme: theme, still: still);
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 200));
          }
          expect(t.binding.hasScheduledFrame, playing && !still);
          await t.pumpWidget(const SizedBox());
        }
      }
    },
  );

  testWidgets('tiles are left out when switched off or not supported', (
    t,
  ) async {
    await show(
      t,
      await online(live: sample),
      Settings(saved: {'tiles': false}),
    );
    await t.pumpAndSettle();
    expect(find.byType(VolumeTile), findsNothing);
    await show(t, await online(), Settings());
    await t.pumpAndSettle();
    expect(find.byType(VolumeTile), findsNothing);
    expect(find.byType(DeckKey), findsNWidgets(6));
  });

  test('a status without any parts is fine', () {
    final live = Live.from(const {});
    expect(
      (live.cpu, live.volume, live.micMuted, live.boxes),
      (null, null, null, null),
    );
  });

  testWidgets('every screen fits every theme, size and text size', (t) async {
    for (final theme in allThemes) {
      for (final (size, text) in [
        (const Size(320, 560), 1.0),
        (const Size(390, 844), 2.0),
        (const Size(844, 390), 1.0),
        (const Size(640, 320), 1.3),
      ]) {
        Future<void> screen(Settings s, {bool result = false}) async {
          final c = await online();
          if (result) {
            c.results['git'] = failed;
            c.shown = 'git';
          }
          await show(t, c, s, size: size, text: text, theme: theme);
          await t.pumpAndSettle();
          await t.pumpWidget(const SizedBox());
        }

        await screen(Settings());
        for (final live in [sample.but(playing: false), const Live()]) {
          final c = await online(live: live);
          await show(t, c, Settings(), size: size, text: text, theme: theme);
          await t.pumpAndSettle();
          await t.pumpWidget(const SizedBox());
        }
        await screen(Settings(), result: true);
        await screen(Settings()..open(Panel.settings));
        await screen(Settings()..open(Panel.theme));
      }
    }
  });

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
