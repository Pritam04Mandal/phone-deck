@Tags(['golden'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/models.dart';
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
        News? news,
        Live? live,
      }) async {
        final c = await online(live: live);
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
        c.news = news;
        final s = Settings(saved: {'look': theme.look.name});
        if (panel != null) s.open(panel);
        await show(t, c, s, size: size, theme: theme);
        // The record turns for as long as the music plays, so this cannot wait for it to settle.
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await expectLater(
          find.byType(Home),
          matchesGoldenFile('goldens/$name-${nameOf(theme)}.png'),
        );
        await t.pumpWidget(const SizedBox());
      }

      const wide = Size(844, 390);
      const none = Live(song: (title: '', artist: '', playing: false));
      await picture('03-setup', setup: true);
      await picture('04-live', live: sample);
      await picture('04-live-phone', live: sample, size: const Size(360, 740));
      await picture('05-live-wide', live: sample, size: wide);
      await picture('04-live-none', live: none);
      await picture('05-live-none-wide', live: none, size: wide);
      await picture('04-deck');
      await picture('05-deck-wide', size: const Size(844, 390));
      await picture('06-result', result: true);
      await picture('07-offline', offline: true);
      await picture('08-settings', panel: Panel.settings);
      await picture('09-theme', panel: Panel.theme);
      await picture(
        '30-news',
        live: sample,
        news: const News(
          NewsKind.done,
          'Claude finished in phone-deck',
          'The export button works on Safari now, and all tests pass.',
        ),
      );
      await picture(
        '30-news-wide',
        live: sample,
        size: wide,
        news: const News(
          NewsKind.ask,
          'Claude needs you in phone-deck',
          'Claude needs your permission to use Bash',
        ),
      );
      debugDisableShadows = true;
    });
  }
}
