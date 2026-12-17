import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'models.dart';

/// The buttons: pages of six that can be swiped, with tabs below.
class DeckView extends StatefulWidget {
  const DeckView(this.c, {super.key});
  final DeckConnection c;

  @override
  State<DeckView> createState() => _DeckViewState();
}

// Kept outside the widget, so coming back from a result shows the same page.
int _page = 0;

class _DeckViewState extends State<DeckView> {
  late final _pages = PageController(
    initialPage: _page.clamp(0, _last(widget.c.deck!)),
  );

  static int _last(Deck d) => d.pages.isEmpty ? 0 : d.pages.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (MediaQuery.disableAnimationsOf(context)) return _pages.jumpToPage(i);
    _pages.animateToPage(
      i,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, deck = c.deck!;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
          child: _Header(c, deck),
        ),
        Expanded(
          child: PageView(
            controller: _pages,
            onPageChanged: (i) => _page = i,
            clipBehavior: Clip.none, // lets the glow spread past the edge
            physics: const BouncingScrollPhysics(),
            children: [for (final p in deck.pages) _Keys(c, p)],
          ),
        ),
        if (deck.pages.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: _Tabs(deck, _pages, _go),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.c, this.deck);
  final DeckConnection c;
  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final last = c.last;
    final waiting = c.confirming;
    final bad = waiting || c.notice != null || last?.ok == false;
    final line =
        c.notice ??
        (waiting
            ? 'Tap again to run'
            : last == null
            ? '${deck.os}, ready'
            : '${last.button.label}: ${last.line}');
    final open = c.notice == null && last != null
        ? () => c.openResult(last.button.id)
        : null;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deck.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Lit.style(30, weight: 700, height: 1.1),
              ),
              const SizedBox(height: 2),
              Semantics(
                liveRegion: true,
                button: open != null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: open,
                  child: Text(
                    line,
                    maxLines:
                        1, // a second line would move the keys under the finger
                    overflow: TextOverflow.ellipsis,
                    style: Lit.style(15, color: bad ? Lit.bad : Lit.good),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const DeckIcon('usb', size: 22, color: Lit.good),
        const SizedBox(width: 6),
        Text('USB', style: Lit.style(15, weight: 600, color: Lit.good)),
      ],
    );
  }
}

class _Keys extends StatelessWidget {
  const _Keys(this.c, this.page);
  final DeckConnection c;
  final DeckPage page;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    return GridView.count(
      clipBehavior: Clip.none,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      crossAxisCount: wide ? 6 : 3,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 110 / 125,
      children: [
        for (final b in page.buttons)
          DeckKey(
            key: ValueKey(b.id),
            label: b.label,
            icon: b.icon,
            color: b.color,
            state: c.keyState(b.id),
            onPress: () => c.press(b.id),
          ),
      ],
    );
  }
}

/// Page names. The white highlight follows the finger while swiping.
class _Tabs extends StatelessWidget {
  const _Tabs(this.deck, this.pages, this.go);
  final Deck deck;
  final PageController pages;
  final void Function(int) go;

  @override
  Widget build(BuildContext context) => Container(
    height: 54,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Lit.surface,
      borderRadius: BorderRadius.circular(27),
    ),
    child: AnimatedBuilder(
      animation: pages,
      builder: (context, _) {
        final n = deck.pages.length;
        final ready = pages.hasClients && pages.position.hasContentDimensions;
        final at = ((ready ? pages.page : null) ?? _page.toDouble()).clamp(
          0.0,
          n - 1.0,
        );
        return Stack(
          children: [
            Align(
              alignment: Alignment(at / (n - 1) * 2 - 1, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Lit.text,
                    borderRadius: BorderRadius.circular(23),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (i, p) in deck.pages.indexed)
                  Expanded(child: _tab(p.name, i, at.round() == i)),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget _tab(String name, int i, bool on) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => go(i),
      child: Center(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Lit.style(
            16,
            weight: 600,
            color: on ? Lit.background : Lit.muted,
          ),
        ),
      ),
    ),
  );
}
