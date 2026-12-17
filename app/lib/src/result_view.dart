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
    final r = c.results[c.shown]!;
    final state = c.keyState(r.button.id);
    final again = switch (state) {
      KeyState.running => 'Running',
      KeyState.confirm => 'Tap again to run',
      _ => 'Run again',
    };
    final run = WideButton(
      again,
      onPress: state == KeyState.running ? null : () => c.press(r.button.id),
    );
    final back = WideButton(
      'Back to buttons',
      main: false,
      onPress: c.closeResult,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final top = [
          _title(r),
          const SizedBox(height: 16),
          _summary(r, state),
          const SizedBox(height: 20),
          Text('What the computer said', style: Lit.style(17, weight: 600)),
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

  Widget _title(PressResult r) => Row(
    children: [
      Semantics(
        button: true,
        label: 'Back',
        child: GestureDetector(
          onTap: c.closeResult,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Lit.surface,
              shape: BoxShape.circle,
            ),
            child: const DeckIcon('back', color: Lit.text),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          r.button.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Lit.style(26, weight: 700, height: 1.1),
        ),
      ),
    ],
  );

  Widget _summary(PressResult r, KeyState state) {
    final color = Lit.color(r.button.color);
    final running = state == KeyState.running;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Lit.surface,
        borderRadius: BorderRadius.circular(Lit.radius),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.fill,
              borderRadius: BorderRadius.circular(19),
              boxShadow: [
                if (color.glows)
                  BoxShadow(
                    color: color.fill.withValues(alpha: .4),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
            child: DeckIcon(r.button.icon, size: 35, color: color.ink),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    running ? 'Running' : (r.ok ? 'Worked' : 'Failed'),
                    style: Lit.style(28, weight: 700, height: 1.1),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    running
                        ? 'On ${c.deck!.name}'
                        : 'On ${c.deck!.name}, ${r.after}',
                    style: Lit.style(15),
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
        color: const Color(0xFF15181D),
        borderRadius: BorderRadius.circular(Lit.radius),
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
