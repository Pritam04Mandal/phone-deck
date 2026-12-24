@Tags(['golden'])
library;

import 'dart:io';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/desktop/config.dart';
import 'package:phone_deck/src/desktop/desk.dart';
import 'package:phone_deck/src/desktop/tray_view.dart';
import 'package:phone_deck/src/desktop/window.dart';

import 'desktop_helpers.dart';
import 'helpers.dart';

/// Pictures of every screen of the desktop window, to compare with design/screens/desktop-*.
void main() {
  setUpAll(() async {
    await loadFonts();
    final consolas = File(r'C:\Windows\Fonts\consola.ttf');
    if (consolas.existsSync()) {
      final bytes = consolas.readAsBytesSync();
      final font = FontLoader('Consolas')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await font.load();
    }
  });

  for (final theme in const [DeckTheme.deskDark, DeckTheme.deskLight]) {
    testWidgets('desktop looks: ${theme.brightness.name}', (t) async {
      debugDisableShadows = false;

      Future<void> picture(
        String name, {
        Section section = Section.buttons,
        void Function(FakeService s)? service,
        void Function(Desk d)? then,
        Future<void> Function()? act,
      }) async {
        final s = FakeService()..activity = samplePresses();
        service?.call(s);
        final desk = Desk(
          s,
          pickFolder: (_) async => null,
          login: Login(read: () async => true, write: (_) async => true),
        );
        await desk.refresh();
        await desk.readLogin();
        desk.go(section);
        await desk.refresh();
        desk.choose('git');
        then?.call(desk);
        await showDesk(t, DeskApp(desk, child: DeskView(desk)), theme: theme);
        await t.pumpAndSettle();
        await act?.call();
        await t.pumpAndSettle();
        await expectLater(
          find.byType(DeskApp),
          matchesGoldenFile('goldens/desk-$name-${theme.brightness.name}.png'),
        );
        await t.pumpWidget(const SizedBox());
        desk.dispose();
      }

      await picture('11-buttons');
      await picture('11-buttons-blocks', then: (d) => d.setLook(Look.blocks));
      await picture(
        '11-buttons-new',
        then: (d) {
          d.choosePage(1);
          d.addButton();
          d.changeKind(Kind.run);
        },
      );
      await picture(
        '11-buttons-icons',
        act: () => t.tap(find.bySemanticsLabel('Icon, git')),
      );
      await picture(
        '11-buttons-containers',
        service: (s) =>
            s.pages.add({'name': 'Containers', 'buttons': boxButtons()}),
        then: (d) => d.choosePage(2),
      );
      await picture(
        '11-buttons-hidden',
        service: (s) => s.pages[1]['hidden'] = true,
        then: (d) => d.choosePage(1),
      );
      await picture('12-templates', section: Section.templates);
      await picture('13-phones', section: Section.phones);
      await picture(
        '13-phones-none',
        section: Section.phones,
        service: (s) => s
          ..phones = []
          ..plugged = [],
      );
      await picture('20-settings', section: Section.settings);
      await picture(
        '21-activity',
        section: Section.activity,
        then: (d) => d.showEntry(d.activity[1]),
      );

      final s = FakeService()..paused = true;
      final desk = Desk(s);
      await desk.refresh();
      await showDesk(
        t,
        DeskApp(
          desk,
          child: TrayView(desk, onOpen: ([_]) {}, onQuit: () {}, onHide: () {}),
        ),
        theme: theme,
        size: Size(TrayView.width, TrayView.heightFor(desk)),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(DeskApp),
        matchesGoldenFile('goldens/desk-19-tray-${theme.brightness.name}.png'),
      );
      await t.pumpWidget(const SizedBox());
      desk.dispose();
      debugDisableShadows = true;
    });
  }
}
