import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'theme.dart';

/// Which page is shown, including the moments between two pages.
class PageSlider {
  PageSlider({
    required TickerProvider vsync,
    required int page,
    required this.count,
    this.onChanged,
  }) : _page = page,
       _at = AnimationController.unbounded(
         vsync: vsync,
         value: page.toDouble(),
       );

  final AnimationController _at;
  final ValueChanged<int>? onChanged;
  int count;
  int _page;
  double _pulled = 0;

  Animation<double> get at => _at;
  int get page => _page;

  void pull(double dx, double width) {
    _pulled += dx;
    final end =
        (_page == 0 && _pulled > 0) || (_page == count - 1 && _pulled < 0);
    _at.value =
        _page -
        _pulled * (end ? Motion.rubberBand : 1) / (width + Motion.pageGap);
  }

  void begin() => _pulled = 0;

  void release({required bool still}) {
    final far = _pulled.abs() > Motion.swipeChanges;
    go(far ? _page - _pulled.sign.toInt() : _page, still: still);
  }

  void go(int to, {required bool still}) {
    _pulled = 0;
    final next = to.clamp(0, count - 1);
    if (next != _page) {
      _page = next;
      onChanged?.call(next);
    }
    if (still) {
      _at.value = next.toDouble();
    } else {
      _at.animateTo(
        next.toDouble(),
        duration: Motion.slide,
        curve: Motion.spring,
      );
    }
  }

  void dispose() => _at.dispose();
}

/// Pages side by side. They follow the finger, and pull back softly at the ends.
class SwipePages extends StatelessWidget {
  const SwipePages({
    super.key,
    required this.slider,
    required this.pages,
    this.spill = 18,
  });

  final PageSlider slider;
  final List<Widget> pages;

  /// How far glows and passing pages may show beside the pages.
  final double spill;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => slider.begin(),
        onHorizontalDragUpdate: (d) => slider.pull(d.delta.dx, box.maxWidth),
        onHorizontalDragEnd: (_) => slider.release(still: still),
        onHorizontalDragCancel: () => slider.release(still: still),
        child: AnimatedBuilder(
          animation: slider.at,
          builder: (context, _) => ClipRect(
            clipper: _Spill(spill),
            // At rest nothing is cut off, so the glow of the keys fades out fully.
            clipBehavior: slider.at.value == slider.at.value.roundToDouble()
                ? Clip.none
                : Clip.hardEdge,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                for (final (i, p) in pages.indexed)
                  Offstage(
                    offstage: (i - slider.at.value).abs() >= 1,
                    child: Transform.translate(
                      offset: Offset(
                        (i - slider.at.value) * (box.maxWidth + Motion.pageGap),
                        0,
                      ),
                      child: p,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Spill extends CustomClipper<Rect> {
  const _Spill(this.by);
  final double by;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-by, -60, size.width + by, size.height + 60);

  @override
  bool shouldReclip(_Spill old) => old.by != by;
}

/// A row of choices with a highlight that slides between them.
class PillTabs extends StatelessWidget {
  const PillTabs({
    super.key,
    required this.labels,
    required this.at,
    required this.onPick,
    this.track,
    this.offColor,
  });

  final List<String> labels;
  final Animation<double> at;
  final ValueChanged<int> onPick;
  final Color? track, offColor;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final n = labels.length;
    return Container(
      height: t.lit ? 54 : 56,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: track ?? t.track,
        borderRadius: BorderRadius.circular(28),
      ),
      child: AnimatedBuilder(
        animation: at,
        builder: (context, _) {
          final on = at.value.round().clamp(0, n - 1);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: Alignment(
                  n == 1 ? 0 : at.value / (n - 1) * 2 - 1,
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.main.fill,
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, name) in labels.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == on,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onPick(i),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: Motion.fade,
                              style: t.style(
                                16,
                                weight: 600,
                                color: i == on
                                    ? t.main.ink
                                    : offColor ?? t.tabOff,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              child: Text(name),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Tabs for a plain choice, such as System, Light or Dark.
class ChoiceTabs extends StatefulWidget {
  const ChoiceTabs({
    super.key,
    required this.labels,
    required this.chosen,
    required this.onPick,
  });

  final List<String> labels;
  final int chosen;
  final ValueChanged<int> onPick;

  @override
  State<ChoiceTabs> createState() => _ChoiceTabsState();
}

class _ChoiceTabsState extends State<ChoiceTabs>
    with SingleTickerProviderStateMixin {
  late final _at = AnimationController.unbounded(
    vsync: this,
    value: widget.chosen.toDouble(),
  );

  @override
  void didUpdateWidget(ChoiceTabs old) {
    super.didUpdateWidget(old);
    if (old.chosen == widget.chosen) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _at.value = widget.chosen.toDouble();
    } else {
      _at.animateTo(
        widget.chosen.toDouble(),
        duration: Motion.highlight,
        curve: Motion.spring,
      );
    }
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return PillTabs(
      labels: widget.labels,
      at: _at,
      onPick: widget.onPick,
      track: t.surface,
      offColor: t.text,
    );
  }
}
