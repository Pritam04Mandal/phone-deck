import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'config.dart';
import 'desk.dart';
import 'kit.dart';

/// Ready-made pages.
class TemplatesView extends StatelessWidget {
  const TemplatesView(this.desk, {super.key});
  final Desk desk;

  static const _gap = 16.0, _least = 340.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 18,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Expanded(
            child: Heading(
              'Start from a template',
              detail: 'Each one adds a page of six buttons you can change. They work in both themes.',
            ),
          ),
          DeskButton(
            'Empty page',
            icon: 'plus',
            height: 48,
            onTap: () => desk.addPages(const [PageSpec('New page', [])]),
          ),
        ],
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (_, box) {
            final across = ((box.maxWidth + _gap) / (_least + _gap))
                .floor()
                .clamp(1, 4);
            final width = (box.maxWidth - _gap * (across - 1)) / across;
            return SingleChildScrollView(
              child: Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final x in desk.templates)
                    SizedBox(width: width, child: _Card(desk, x)),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card(this.desk, this.template);
  final Desk desk;
  final Template template;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), pages = template.pages;
    final added = pages.every((p) => desk.pages.any((x) => x.name == p.name));
    return Panel(
      padding: const EdgeInsets.all(18),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.output,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              spacing: 9,
              children: [
                for (final b in pages.first.buttons)
                  Expanded(
                    child: AspectRatio(aspectRatio: 1, child: _icon(t, b)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Heading(template.title, size: 21),
          const SizedBox(height: 4),
          Text(
            template.about,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.style(15, color: t.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          DeskButton(
            added
                ? 'Add another copy'
                : pages.length == 1
                ? 'Add this page'
                : 'Add ${pages.length} pages',
            tone: added ? Tone.quiet : Tone.main,
            onTap: () => desk.addPages(pages),
          ),
        ],
      ),
    );
  }

  Widget _icon(DeckTheme t, Spec b) {
    final look = t.key(b.color);
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: look.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DeckIcon(b.icon, color: look.ink),
    );
  }
}
