import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'settings.dart';

const appVersion = '0.1';

/// design/screens 08-settings, without the rows whose features do not exist yet.
class SettingsView extends StatelessWidget {
  const SettingsView(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return _Sheet(
      top: TitleRow('Settings', onBack: s.back),
      body: [
        LinkRow(
          icon: 'star',
          paint: t.themeTile,
          title: 'Theme',
          value: s.look.label,
          onPress: () => s.open(Panel.theme),
        ),
        Tile(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(
            children: [
              SwitchRow(
                'Keep screen on',
                detail: 'While the deck is open',
                on: s.awake,
                onChanged: s.setAwake,
              ),
              SwitchRow(
                'Vibrate on press',
                on: s.vibrate,
                onChanged: s.setVibrate,
              ),
              SwitchRow(
                'Show live tiles',
                detail: 'CPU, music, volume, containers',
                on: s.tiles,
                onChanged: s.setTiles,
              ),
            ],
          ),
        ),
        Text(
          'To add or change buttons, open config.json on your computer. To move one here, hold it and drag.',
          style: t.style(15, color: t.muted, height: 1.45),
        ),
      ],
      bottom: Springy(
        scale: 1,
        onTap: () => s.open(Panel.licences),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.centerLeft,
          child: Text(
            'Phone Deck $appVersion, open source fonts and licences',
            style: t.style(14, color: t.muted),
          ),
        ),
      ),
    );
  }
}

/// A title, content that scrolls when it does not fit, and something held at the bottom.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.top, required this.body, this.bottom});
  final Widget top;
  final List<Widget> body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        top,
        const SizedBox(height: 16),
        Expanded(
          child: ListView.separated(
            clipBehavior: Clip.none,
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: body.length,
            itemBuilder: (_, i) => body[i],
            separatorBuilder: (_, _) => const SizedBox(height: 16),
          ),
        ),
        ?bottom,
      ],
    ),
  );
}

/// design/screens 09-theme.
class ThemeView extends StatelessWidget {
  const ThemeView(this.s, {super.key});
  final Settings s;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    return LayoutBuilder(
      builder: (context, box) {
        final head = [
          TitleRow('Theme', onBack: s.back),
          const SizedBox(height: 16),
          ChoiceTabs(
            labels: [for (final m in Mode.values) m.label],
            chosen: s.mode.index,
            onPick: (i) => s.setMode(Mode.values[i]),
          ),
          const SizedBox(height: 16),
          Text(
            'System follows your phone. Your buttons stay the same.',
            style: t.style(15, color: t.muted, height: 1.45),
          ),
          const SizedBox(height: 16),
        ];
        final cards = [
          for (final look in Look.values)
            _Card(look, look == s.look, () => s.setLook(look)),
        ];
        final done = WideButton('Done', onPress: s.back);
        final roomy =
            box.maxHeight >= 700 &&
            MediaQuery.textScalerOf(context).scale(16) <= 24;
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (roomy) ...[
                ...head,
                Expanded(child: cards[0]),
                const SizedBox(height: 16),
                Expanded(child: cards[1]),
              ] else
                Expanded(
                  child: ListView(
                    children: [
                      ...head,
                      if (wide)
                        Row(
                          children: [
                            for (final (i, c) in cards.indexed) ...[
                              if (i > 0) const SizedBox(width: 16),
                              Expanded(child: SizedBox(height: 230, child: c)),
                            ],
                          ],
                        )
                      else
                        for (final (i, c) in cards.indexed) ...[
                          if (i > 0) const SizedBox(height: 16),
                          SizedBox(height: 260, child: c),
                        ],
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              done,
            ],
          ),
        );
      },
    );
  }
}

/// A small picture of a theme, in the mode that is in use now.
class _Card extends StatelessWidget {
  const _Card(this.look, this.on, this.pick);
  final Look look;
  final bool on;
  final VoidCallback pick;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final radius = t.lit ? 26.0 : 30.0;
    return MergeSemantics(
      child: Semantics(
        selected: on,
        child: Springy(
          onTap: pick,
          scale: Motion.widePress,
          child: AnimatedContainer(
            duration: Motion.colour,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                width: 4,
                color: t.main.fill.withValues(alpha: on ? 1 : 0),
              ),
            ),
            child: Column(
              children: [
                Expanded(child: _picture(t.dark)),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          look.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.style(19, weight: 700),
                        ),
                      ),
                      Text(
                        on ? 'In use' : 'Tap to use',
                        style: t.style(15, weight: 600, color: t.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _picture(bool dark) {
    final lit = look == Look.lit;
    final theme = DeckTheme.pick(
      look,
      dark ? Brightness.dark : Brightness.light,
    );
    final plain = dark
        ? (lit ? theme.raised : const Color(0xFF3A3F49))
        : const Color(0xFFFFFFFF);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: LayoutBuilder(
        builder: (_, box) {
          const gap = 8.0;
          final w = (box.maxWidth - 5 * gap) / 6, h = (box.maxHeight - gap) / 2;
          Widget block(
            int col,
            int row,
            Color color, {
            int cols = 1,
            int rows = 1,
            bool glow = false,
          }) => Positioned(
            left: col * (w + gap),
            top: row * (h + gap),
            width: cols * (w + gap) - gap,
            height: rows * (h + gap) - gap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(cols > 1 && !lit ? 12 : 10),
                boxShadow: [
                  if (glow)
                    BoxShadow(
                      color: color.withValues(alpha: .53),
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                ],
              ),
            ),
          );
          return Stack(
            clipBehavior: Clip.none,
            children: lit
                ? [
                    block(0, 0, plain, cols: 3),
                    block(3, 0, plain, cols: 3),
                    for (final (i, c) in const [
                      'blue',
                      'green',
                      'orange',
                      'pink',
                      'cyan',
                      'dark',
                    ].indexed)
                      block(i, 1, theme.key(c).fill, glow: true),
                  ]
                : [
                    block(0, 0, theme.waiting.fill, cols: 2, rows: 2),
                    block(2, 0, theme.alarm.fill, cols: 2),
                    block(4, 0, plain),
                    block(5, 0, plain),
                    block(2, 1, theme.done.fill),
                    block(3, 1, plain),
                    block(4, 1, theme.picture.fill, cols: 2),
                  ],
          );
        },
      ),
    );
  }
}

/// The licences of the fonts, and of every package in the app.
class LicencesView extends StatefulWidget {
  const LicencesView(this.s, {super.key});
  final Settings s;

  /// The fonts' own licences are not part of any package list, so they are added here.
  static void addFonts() => LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Outfit', 'Outfit-OFL.txt'),
      ('Bricolage Grotesque', 'BricolageGrotesque-OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        'Font: $name',
      ], await rootBundle.loadString('packages/deck_ui/fonts/$file'));
    }
  });

  @override
  State<LicencesView> createState() => _LicencesViewState();
}

class _LicencesViewState extends State<LicencesView> {
  late final _all = LicenseRegistry.licenses.toList();

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return FutureBuilder(
      future: _all,
      builder: (context, found) {
        final list = [...?found.data]
          ..sort((a, b) => _rank(a) - _rank(b)); // the fonts first
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 0),
          child: Column(
            children: [
              TitleRow('Licences', onBack: widget.s.back),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (_, i) => Tile(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          list[i].packages.join(', '),
                          style: t.style(17, weight: 600),
                        ),
                        for (final p in list[i].paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              p.text,
                              style: t.style(14, color: t.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static int _rank(LicenseEntry e) =>
      e.packages.first.startsWith('Font: ') ? 0 : 1;
}
