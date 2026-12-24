import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/desktop/config.dart';
import 'package:phone_deck/src/desktop/desk.dart';
import 'package:phone_deck/src/desktop/grid.dart';
import 'package:phone_deck/src/desktop/kit.dart';
import 'package:phone_deck/src/desktop/tray_view.dart';
import 'package:phone_deck/src/desktop/window.dart';

import 'desktop_helpers.dart';
import 'helpers.dart' show loadFonts;

void main() {
  setUpAll(loadFonts);

  group('typed commands', () {
    test('split as Windows programs do', () {
      expect(splitWords('git pull'), ['git', 'pull']);
      expect(splitWords('  a   b '), ['a', 'b']);
      expect(splitWords(r'"C:\Program Files\x.exe" -a'), [
        r'C:\Program Files\x.exe',
        '-a',
      ]);
      expect(splitWords(r'C:\a\b.exe'), [r'C:\a\b.exe']);
      expect(splitWords(r'say \"hi\"'), ['say', '"hi"']);
      expect(splitWords('x ""'), ['x', '']);
      expect(splitWords(''), isEmpty);
    });

    test('come back the same', () {
      for (final words in [
        ['git', 'pull'],
        [r'C:\Program Files\x.exe', '', 'a b'],
        [r'C:\dir with space\', 'next'],
        [r'\\server\share', r'a\"b', '"', r'\"', r'x\\" y'],
        ['sh', '-c', 'echo "a b" | wc'],
      ]) {
        expect(splitWords(joinWords(words)), words);
      }
    });
  });

  test('a button keeps its actions through an edit', () {
    final m = button(
      'x',
      'X',
      'git',
      'pink',
      {
        'run': ['git', 'commit', '-m', 'two words'],
        'dir': '~/a',
      },
      confirm: true,
      windows: {'hotkey': 'ctrl+s'},
    );
    expect(Spec.from(m).toJson(), m);
    expect(const Act(Kind.url, 'example.com').toJson(), {
      'url': 'https://example.com',
    });
  });

  group('desk', () {
    late FakeService service;
    late Desk desk;
    setUp(() async {
      service = FakeService();
      desk = Desk(service);
      await desk.refresh();
    });
    tearDown(() => desk.dispose());

    test('opens on Phones until one is paired', () async {
      expect(desk.section, Section.buttons);
      service.phones = [];
      final empty = Desk(service);
      await empty.refresh();
      expect(empty.section, Section.phones);
      empty.dispose();
    });

    test('keeps a change until it is saved', () async {
      desk.choose('git');
      desk.change((b) => b.but(label: 'Pull'));
      expect(desk.unsaved, isTrue);
      await desk.refresh();
      expect(desk.button!.label, 'Pull');
      await desk.saveButton();
      expect(desk.unsaved, isFalse);
      expect(service.pages[0]['buttons'][3]['label'], 'Pull');
    });

    test('a refused change is shown and not lost', () async {
      desk.choose('git');
      desk.change((b) => b.but(label: 'Pull'));
      service.refuses = 'No';
      await desk.saveButton();
      expect(desk.toast, (text: 'No', ok: false));
      expect(desk.unsaved, isTrue);
    });

    test('an action for Windows leaves the one for all alone', () async {
      desk.choose('git');
      desk.chooseSystem(System.windows);
      desk.changeAct(desk.act.but(value: 'git fetch'));
      await desk.saveButton();
      final b = service.pages[0]['buttons'][3];
      expect(b['action']['run'], ['git', 'pull']);
      expect(b['windows']['run'], ['git', 'fetch']);
    });

    test('adds a button, with an icon that follows what it does', () async {
      desk.choosePage(1);
      desk.addButton();
      await desk.saveButton();
      expect(desk.toast!.ok, isFalse);
      desk.changeKind(Kind.run);
      expect(desk.button!.icon, 'terminal');
      desk.change((b) => b.but(icon: 'star'));
      desk.changeAct(desk.act.but(value: 'ping localhost'));
      expect(desk.button!.icon, 'star');
      await desk.saveButton();
      expect(service.pages[1]['buttons'], hasLength(2));
      expect(service.pages[1]['buttons'][1]['action']['run'], [
        'ping',
        'localhost',
      ]);
    });

    test('copies of a template get ids of their own', () async {
      await desk.addPages(desk.templates.first.pages);
      await desk.addPages(desk.templates.first.pages);
      final ids = [
        for (final p in service.pages)
          for (final b in p['buttons']) b['id'],
      ];
      expect(ids.toSet(), hasLength(ids.length));
      expect(desk.page, 3);
    });

    test('renames and deletes a page', () async {
      desk.choosePage(1);
      await desk.renamePage('Music');
      expect(service.pages[1]['name'], 'Music');
      await desk.deletePage();
      expect(service.pages, hasLength(1));
      expect(desk.page, 0);
    });

    test('hides a page, but never the last one on the phone', () async {
      await desk.hidePage(true);
      expect(service.pages[0]['hidden'], isTrue);
      expect(desk.canLeave, isTrue);
      desk.choosePage(1);
      expect(desk.canLeave, isFalse);
      desk.choosePage(0);
      await desk.renamePage('Work');
      expect(service.pages[0]['hidden'], isTrue);
      await desk.hidePage(false);
      expect(service.pages[0].containsKey('hidden'), isFalse);
    });

    test('changes every container button of a page at once', () async {
      expect(desk.boxes, isNull); // only one of them on this page
      service.pages.add({'name': 'Boxes', 'buttons': boxButtons()});
      await desk.refresh();
      desk.choosePage(2);
      expect(desk.boxes!.name, 'api');
      await desk.changeBoxes(engine: 'docker');
      await desk.changeBoxes(name: 'web');
      final b = service.pages[2]['buttons'];
      expect(b[0]['action']['run'], ['docker', 'ps', '--all']);
      expect(b[1]['action']['run'], ['docker', 'start', 'web']);
      expect(b[1]['label'], 'Start web');
      expect(b[4]['action']['run'], ['docker', 'logs', '--tail', '20', 'web']);
      expect(b[5]['action']['run'], ['docker', 'stats', '--no-stream']);
      expect(service.pages[0]['buttons'][5]['action']['run'][0], 'podman');
    });

    test('turns the Claude Code popups on and off', () async {
      await desk.setClaude(true);
      expect(desk.state!.claude, 'on');
      await desk.setClaude(false);
      expect(desk.state!.claude, 'off');
    });

    test('hotkey screenshots become ones that save and copy', () async {
      expect(desk.hotkeyShots, hasLength(1));
      await desk.convertShots();
      expect(service.pages[0]['buttons'][4]['windows'], {
        'screenshot': 'screen',
      });
      expect(desk.hotkeyShots, isEmpty);
      await desk.setShots(r'D:\Shots');
      expect(desk.state!.shots, r'D:\Shots');
    });

    test('says what happens while pairing', () async {
      final said = <String?>[];
      desk.addListener(() => said.add(desk.pairing));
      await desk.pair('s1');
      expect(said, contains('Look at Pixel and tap Pair.'));
      expect(desk.pairing, isNull);
      expect(desk.toast!.text, 'Paired with Pixel.');
    });

    test('starting at sign-in is shown as Windows has it', () async {
      var on = false, allowed = true;
      final d = Desk(
        service,
        login: Login(
          read: () async => on,
          write: (v) async {
            if (allowed) on = v;
            return allowed;
          },
        ),
      );
      expect(d.atLogin, isNull, reason: 'no switch until it is known');
      await d.readLogin();
      expect(d.atLogin, isFalse);
      await d.setLogin(true);
      expect(d.atLogin, isTrue);
      allowed = false;
      await d.setLogin(false);
      expect(d.atLogin, isTrue);
      expect(d.toast!.text, 'Windows did not allow this change');
      d.dispose();
      expect(
        Desk(service).atLogin,
        isNull,
        reason: 'no switch where it cannot be changed',
      );
    });

    test('notices that the service stopped', () async {
      service.running = false;
      await desk.refresh();
      expect(desk.running, isFalse);
    });
  });

  testWidgets('a drag moves a button and saves the order', (t) async {
    final (service, desk) = await _open(t);
    final from = t.getCenter(_key('VS Code'));
    final to = t.getCenter(_key('Browser'));
    final g = await t.startGesture(from, kind: PointerDeviceKind.mouse);
    await g.moveBy(const Offset(4, 0));
    await t.pump();
    expect(_saves(service), 0);
    await g.moveTo(to);
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect([for (final b in service.pages[0]['buttons']) b['id']].take(3), [
      'term',
      'web',
      'code',
    ]);
    expect(desk.chosen, 'code');
    await _close(t, desk);
  });

  testWidgets('a refused move puts the button back', (t) async {
    final (service, desk) = await _open(t);
    service.refuses = 'No';
    final at = t.getCenter(_key('VS Code'));
    await t.dragFrom(
      at,
      t.getCenter(_key('Browser')) - at,
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    expect(t.getCenter(_key('VS Code')), at);
    await _close(t, desk);
  });

  testWidgets('Alt and an arrow key move the focused button', (t) async {
    final (service, desk) = await _open(t);
    Focus.of(t.element(_key('Git pull'))).requestFocus();
    await t.pump();
    await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await t.pumpAndSettle();
    expect(service.pages[0]['buttons'][0]['id'], 'git');
    await _close(t, desk);
  });

  testWidgets('typing a name shows on the button, and Save sends it', (
    t,
  ) async {
    final (service, desk) = await _open(t);
    await t.enterText(find.byType(EditableText).first, 'Editor');
    await t.pump();
    expect(find.text('Editor'), findsWidgets);
    await t.tap(find.text('Save button'));
    await t.pumpAndSettle();
    expect(service.pages[0]['buttons'][0]['label'], 'Editor');
    await _close(t, desk);
  });

  testWidgets('what a button does is chosen from a list', (t) async {
    final (_, desk) = await _open(t);
    await t.tap(find.text('Open an app'));
    await t.pumpAndSettle();
    await t.tap(find.text('Control media'));
    await t.pumpAndSettle();
    expect(desk.act, const Act(Kind.media, 'playpause'));
    expect(find.text('Play or pause'), findsOneWidget);
    await _close(t, desk);
  });

  testWidgets('an icon is chosen from a list', (t) async {
    final (_, desk) = await _open(t);
    await t.tap(find.bySemanticsLabel('Icon, code'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('gamepad'));
    await t.pumpAndSettle();
    expect(desk.button!.icon, 'gamepad');
    await _close(t, desk);
  });

  testWidgets('a page is renamed with the pencil', (t) async {
    final (service, desk) = await _open(t);
    await t.tap(find.bySemanticsLabel('Rename the page'));
    await t.pump();
    await t.enterText(find.byType(EditableText).first, 'Work');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(service.pages[0]['name'], 'Work');
    await _close(t, desk);
  });

  testWidgets('removing a phone needs a second click', (t) async {
    final (service, desk) = await _open(t);
    desk.go(Section.phones);
    await t.pump();
    await t.tap(find.text('Remove').first);
    await t.pump();
    expect(service.phones, hasLength(2));
    await t.tap(find.text('Click again'));
    await t.pumpAndSettle();
    expect(service.phones, hasLength(1));
    await _close(t, desk);
  });

  testWidgets('every screen fits the smallest window', (t) async {
    final service = FakeService()..activity = samplePresses();
    final desk = Desk(service);
    await desk.refresh();
    await showDesk(
      t,
      DeskApp(desk, child: DeskView(desk)),
      size: const Size(1024, 601),
    );
    for (final s in Section.values) {
      desk.go(s);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: s.label);
    }
    service.running = false;
    await desk.refresh();
    await t.pumpAndSettle();
    expect(find.text('Start Phone Deck'), findsOneWidget);
    await _close(t, desk);
  });

  testWidgets('the tray window is as high as what is in it', (t) async {
    for (final (running, phones) in [(true, 2), (true, 0), (false, 0)]) {
      final service = FakeService();
      if (phones == 0) service.phones = [];
      final desk = Desk(service);
      await desk.refresh();
      service.running = running;
      await desk.refresh();
      await showDesk(
        t,
        DeskApp(
          desk,
          child: TrayView(desk, onOpen: ([_]) {}, onQuit: () {}, onHide: () {}),
        ),
        size: Size(TrayView.width, TrayView.heightFor(desk)),
      );
      final scroll = t.state<ScrollableState>(find.byType(Scrollable).first);
      expect(scroll.position.maxScrollExtent, 0);
      expect(
        t.getBottomLeft(find.byType(Press).last).dy,
        TrayView.heightFor(desk) - 12,
      );
      if (running) {
        await t.tap(find.bySemanticsLabel('Pause all buttons').last);
        await t.pumpAndSettle();
        expect(service.paused, isTrue);
      }
      await _close(t, desk);
    }
  });
}

int _saves(FakeService s) => s.asked.where((a) => a == 'save').length;

Future<(FakeService, Desk)> _open(WidgetTester t) async {
  final service = FakeService();
  final desk = Desk(service);
  await desk.refresh();
  await showDesk(t, DeskApp(desk, child: DeskView(desk)));
  return (service, desk);
}

/// Timers of messages that are still shown must not outlive the test.
Future<void> _close(WidgetTester t, Desk desk) async {
  await t.pumpWidget(const SizedBox());
  desk.dispose();
}

/// The button in the preview. Its name is also in the box beside it.
Finder _key(String label) =>
    find.descendant(of: find.byType(ButtonGrid), matching: find.text(label));
