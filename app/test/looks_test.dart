@Tags(['golden'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/screens.dart';
import 'package:phone_deck/src/settings.dart';

import 'helpers.dart';

/// Pictures of every screen in every theme. After a wanted change: flutter test --update-goldens
/// They are made on Windows. Other systems draw letters slightly differently.
void main() {
  setUpAll(loadFonts);

  for (final theme in allThemes) {
    testWidgets('looks: ${nameOf(theme)}', (t) async {
      debugDisableShadows = false; // glows are part of the look
      Future<void> picture(
        String name, {
        Panel? panel,
        Size size = const Size(390, 844),
        bool setup = false,
        bool offline = false,
        bool result = false,
      }) async {
        final c = await online();
        if (setup) c.computer = null;
        if (offline) {
          c
            ..online = false
            ..tried = true;
        }
        if (result) {
          c.results['git'] = failed;
          c.shown = 'git';
        }
        final s = Settings(saved: {'look': theme.look.name});
        if (panel != null) s.open(panel);
        await show(t, c, s, size: size, theme: theme);
        await t.pumpAndSettle();
        await expectLater(
          find.byType(Home),
          matchesGoldenFile('goldens/$name-${nameOf(theme)}.png'),
        );
        await t.pumpWidget(const SizedBox());
      }

      await picture('03-setup', setup: true);
      await picture('04-deck');
      await picture('05-deck-wide', size: const Size(844, 390));
      await picture('06-result', result: true);
      await picture('07-offline', offline: true);
      await picture('08-settings', panel: Panel.settings);
      await picture('09-theme', panel: Panel.theme);
      debugDisableShadows = true;
    });
  }
}
