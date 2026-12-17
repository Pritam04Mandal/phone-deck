import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'models.dart';

/// What happened after a press, from design/screens 06-command-result.
class ResultView extends StatelessWidget {
  const ResultView(this.c, {super.key});
  final DeckConnection c;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final r = c.results[c.shown]!;
    final state = c.keyState(r.button.id);
    final again = switch (state) {
      KeyState.running => 'Running',
      KeyState.confirm => 'Tap again to run',
      _ => 'Run again',
    };
    final run = WideButton(
      again,
      onPress: state == KeyState.running
          ? null
          : () {
              Buzz.press();
              c.press(r.button.id);
            },
    );
    final back = WideButton(
      'Back to buttons',
      main: false,
      onPress: c.closeResult,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final top = [
          TitleRow(r.button.label, onBack: c.closeResult),
          const SizedBox(height: 16),
          _summary(t, r, state == KeyState.running),
          const SizedBox(height: 20),
          Text('What the computer said', style: t.style(17, weight: 600)),
          const SizedBox(height: 16),
        ];
        // Sideways, or with very large text, everything scrolls together.
        final roomy =
            box.maxHeight >= 600 &&
            MediaQuery.textScalerOf(context).scale(16) <= 21;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (roomy) ...[
                ...top,
                Expanded(child: _Output(r, scrolls: true)),
              ] else
                Expanded(child: ListView(children: [...top, _Output(r)])),
              const SizedBox(height: 16),
              if (roomy) ...[
                run,
                const SizedBox(height: 16),
                back,
              ] else
                Row(
                  children: [
                    Expanded(child: run),
                    const SizedBox(width: 10),
                    Expanded(child: back),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _summary(DeckTheme t, PressResult r, bool running) {
    final look = t.key(r.button.color);
    // Lit keys shows the key itself. Colour blocks colours the whole tile by the outcome.
    final paint = t.lit
        ? Paint2(t.surface, t.text)
        : running
        ? t.waiting
        : r.ok
        ? t.worked
        : t.alarm;
    return Tile(
      color: paint.fill,
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          if (t.lit)
            IconTile(
              r.button.icon,
              paint: Paint2(look.fill, look.ink),
              size: 64,
              radius: 19,
              iconSize: 35,
              glows: look.glow != null,
            )
          else
            DeckIcon(r.button.icon, size: 60, color: paint.ink, stroke: 2),
          const SizedBox(width: 16),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    running ? 'Running' : (r.ok ? 'Worked' : 'Failed'),
                    style: t.style(
                      28,
                      weight: 700,
                      height: 1.1,
                      color: paint.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    running
                        ? 'On ${c.deck!.name}'
                        : 'On ${c.deck!.name}, ${r.after}',
                    style: t.style(15, color: paint.ink),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Output extends StatelessWidget {
  const _Output(this.r, {this.scrolls = false});
  final PressResult r;
  final bool scrolls;

  static final _bad = RegExp(
    r'^\s*(error|fatal|failed)\b',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final lines = (r.output.isEmpty ? r.line : r.output).split('\n');
    final text = Text.rich(
      TextSpan(
        children: [
          for (final (i, l) in lines.indexed)
            TextSpan(
              text: i == 0 ? l : '\n$l',
              style: _bad.hasMatch(l)
                  ? const TextStyle(color: Color(0xFFFF9D94))
                  : null,
            ),
        ],
      ),
      style: const TextStyle(
        inherit: false, // the app's own weight would replace this font on some phones
        fontFamily: 'monospace',
        fontWeight: FontWeight.w400,
        textBaseline: TextBaseline.alphabetic,
        fontSize: 14,
        height: 1.6,
        color: Color(0xFFE6E9EF),
        decoration: TextDecoration.none,
      ),
    );
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.output,
        borderRadius: BorderRadius.circular(t.radius),
      ),
      child: scrolls
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: text,
            )
          : Padding(padding: const EdgeInsets.all(18), child: text),
    );
  }
}
