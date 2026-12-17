import 'dart:math';

import 'package:flutter/widgets.dart';

import 'deck_icon.dart';
import 'motion.dart';
import 'theme.dart';

enum KeyState { idle, running, ok, failed, confirm }

/// Held is the key under the finger. The others move aside.
enum Lift { none, held, aside }

/// What a key shows. What it does is known only to the computer.
class DeckButton {
  const DeckButton(this.id, this.label, this.icon, this.color);
  final String id;
  final String label;
  final String icon;
  final String color;
}

/// One key, in either theme.
class DeckKey extends StatefulWidget {
  const DeckKey({
    super.key,
    required this.button,
    required this.onPress,
    this.state = KeyState.idle,
    this.lift = Lift.none,
    this.ready = true,
  });

  final DeckButton button;
  final KeyState state;
  final Lift lift;
  final bool ready; // false dims the key while there is no connection
  final VoidCallback onPress;

  @override
  State<DeckKey> createState() => _DeckKeyState();
}

class _DeckKeyState extends State<DeckKey> with TickerProviderStateMixin {
  late final _ring = AnimationController(vsync: this);
  late final _pop = AnimationController(
    vsync: this,
    duration: Motion.pop,
    value: 1,
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: Motion.shake,
    value: 1,
  );
  late final _shakeX = TweenSequence([
    for (final (i, x) in [...Motion.shakeSteps, 0.0].indexed)
      TweenSequenceItem(
        tween: Tween(
          begin: i == 0 ? 0.0 : Motion.shakeSteps[i - 1],
          end: x,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 1,
      ),
  ]).animate(_shake);

  Offset? _finger; // where the press began, while it still counts as one
  bool _still = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (_started && still == _still)
      return; // a new theme must not replay anything
    _started = true;
    _still = still;
    _show();
  }

  @override
  void didUpdateWidget(DeckKey old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) _show();
  }

  void _show() {
    _ring.stop();
    _ring.value = 0;
    if (_still) return;
    switch (widget.state) {
      case KeyState.running:
        _ring.repeat(period: Motion.orbit);
      case KeyState.confirm:
        _ring.animateTo(1, duration: Motion.secondTap);
      case KeyState.ok:
        _pop.forward(from: 0);
      case KeyState.failed:
        _shake.forward(from: 0);
      case KeyState.idle:
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    _pop.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _press() {
    Buzz.press();
    widget.onPress();
  }

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final label = switch (widget.state) {
      KeyState.confirm => 'Tap again',
      KeyState.failed => 'Failed',
      _ => widget.button.label,
    };
    final down = _finger != null && widget.lift == Lift.none && widget.ready;
    final scale = _still
        ? const Offset(1, 1)
        : switch (widget.lift) {
            Lift.held => const Offset(Motion.liftScale, Motion.liftScale),
            Lift.aside => const Offset(Motion.asideScale, Motion.asideScale),
            _ when down => t.lit ? Motion.litPress : Motion.blocksPress,
            _ when !widget.ready => const Offset(
              Motion.waitScale,
              Motion.waitScale,
            ),
            _ => const Offset(1, 1),
          };
    return Semantics(
      button: true,
      enabled: widget.ready,
      label: widget.state == KeyState.failed
          ? '${widget.button.label}, failed. Open the result'
          : widget.state == KeyState.running
          ? '${widget.button.label}, running'
          : widget.state == KeyState.confirm
          ? '${widget.button.label}, tap again to run'
          : label,
      excludeSemantics: true,
      onTap: widget.onPress,
      // A Listener, because gestures report a touch too late when a swipe is also possible.
      child: Listener(
        onPointerDown: (e) => setState(() => _finger = e.position),
        onPointerMove: (e) {
          final from = _finger;
          if (from != null &&
              (e.position - from).distance > Motion.slipCancels) {
            setState(() => _finger = null);
          }
        },
        onPointerUp: (_) => setState(() => _finger = null),
        onPointerCancel: (_) => setState(() => _finger = null),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _press,
          child: TweenAnimationBuilder(
            tween: Tween(end: scale),
            duration: down ? Motion.pressDown : Motion.pressUp,
            curve: down ? Curves.easeOut : Motion.spring,
            builder: (_, s, child) => Transform.scale(
              scaleX: s.dx,
              scaleY: s.dy,
              filterQuality: widget.lift == Lift.held
                  ? FilterQuality.medium
                  : null,
              child: child,
            ),
            child: AnimatedOpacity(
              duration: Motion.fade,
              opacity: !widget.ready
                  ? Motion.waitOpacity
                  : widget.lift == Lift.aside
                  ? Motion.asideOpacity
                  : 1,
              child: AnimatedBuilder(
                animation: _shakeX,
                builder: (_, child) => Transform.translate(
                  offset: Offset(_shakeX.value, 0),
                  child: child,
                ),
                child: _face(t, label, down),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _face(DeckTheme t, String label, bool down) {
    final s = widget.state;
    final look = s == KeyState.failed || s == KeyState.confirm
        ? t.hot
        : t.key(widget.button.color);
    final held = widget.lift == Lift.held;
    final flare = down || s == KeyState.running;
    final glow = look.glow;
    final icon = switch (s) {
      KeyState.ok => 'tick',
      KeyState.failed => 'cross',
      _ => widget.button.icon,
    };
    return AnimatedContainer(
      duration: Motion.colour,
      decoration: BoxDecoration(
        color: look.fill,
        borderRadius: BorderRadius.circular(t.radius),
        boxShadow: [
          if (held)
            t.lift
          else if (glow != null && flare)
            BoxShadow(color: look.fill, blurRadius: 34, spreadRadius: 4)
          else if (glow != null)
            BoxShadow(color: glow, blurRadius: 22, offset: const Offset(0, 6))
          else
            BoxShadow(color: look.fill.withValues(alpha: 0)),
        ],
      ),
      child: CustomPaint(
        painter: t.lit
            ? Bevel(
                radius: t.radius,
                light: flare ? .5 : (held ? .4 : .28),
                shade: flare || held ? 0 : .18,
              )
            : null,
        foregroundPainter: s == KeyState.running || s == KeyState.confirm
            ? _Ring(
                _ring,
                look.ink,
                t.radius - 4,
                // Without motion the running key is dimmed instead.
                running: s == KeyState.running,
                hidden: _still && s == KeyState.running,
              )
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Opacity(
            opacity: _still && s == KeyState.running ? .55 : 1,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    child: AnimatedBuilder(
                      animation: _pop,
                      builder: (_, child) {
                        final v = Motion.spring.transform(_pop.value);
                        return Transform.rotate(
                          angle: Motion.popTurn * pi / 180 * (1 - v),
                          child: Transform.scale(
                            scale: Motion.popFrom + (1 - Motion.popFrom) * v,
                            child: child,
                          ),
                        );
                      },
                      child: DeckIcon(
                        icon,
                        size: t.lit ? 44 : 32,
                        color: s == KeyState.idle ? look.icon : look.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // A label that is a little too wide shrinks. A much longer one is cut off.
                LayoutBuilder(
                  builder: (_, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * 1.3),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.style(
                          t.lit ? 15 : 13,
                          weight: 600,
                          color: look.ink,
                        ),
                      ),
                    ),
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

/// The light edge on top and the dark edge below that make a lit key look solid.
class Bevel extends CustomPainter {
  const Bevel({required this.radius, this.light = .28, this.shade = 0});
  final double radius, light, shade;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    void edge(double dy, Color color) => canvas.drawDRRectLike(
      box,
      box.shift(Offset(0, dy)),
      Paint()..color = color,
    );
    if (shade > 0) edge(-3, Color.fromRGBO(0, 0, 0, shade));
    if (light > 0) edge(2, Color.fromRGBO(255, 255, 255, light));
  }

  @override
  bool shouldRepaint(Bevel old) =>
      old.radius != radius || old.light != light || old.shade != shade;
}

extension on Canvas {
  /// Fills [box] except where [hole] covers it. The two may only partly overlap.
  void drawDRRectLike(RRect box, RRect hole, Paint paint) => drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addRRect(box),
      Path()..addRRect(hole),
    ),
    paint,
  );
}

/// The arc that circles a running key, or the border that drains while a second tap is possible.
class _Ring extends CustomPainter {
  _Ring(
    this.at,
    this.color,
    this.radius, {
    required this.running,
    required this.hidden,
  }) : super(repaint: at);

  final Animation<double> at;
  final Color color;
  final double radius;
  final bool running, hidden;

  @override
  void paint(Canvas canvas, Size size) {
    if (hidden) return;
    final r = Rect.fromLTRB(4, 4, size.width - 4, size.height - 4);
    final c = Radius.circular(min(radius, r.shortestSide / 2));
    final line = Path()
      ..moveTo(r.left + c.x, r.top)
      ..lineTo(r.right - c.x, r.top)
      ..arcToPoint(Offset(r.right, r.top + c.y), radius: c)
      ..lineTo(r.right, r.bottom - c.y)
      ..arcToPoint(Offset(r.right - c.x, r.bottom), radius: c)
      ..lineTo(r.left + c.x, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - c.y), radius: c)
      ..lineTo(r.left, r.top + c.y)
      ..arcToPoint(Offset(r.left + c.x, r.top), radius: c);
    final whole = line.computeMetrics().first;
    final length = whole.length;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    if (!running) {
      if (at.value < 1) {
        canvas.drawPath(whole.extractPath(0, length * (1 - at.value)), paint);
      }
      return;
    }
    final from = at.value * length, to = from + Motion.orbitLength * length;
    canvas.drawPath(whole.extractPath(from, min(to, length)), paint);
    if (to > length) canvas.drawPath(whole.extractPath(0, to - length), paint);
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.color != color || old.running != running || old.hidden != hidden;
}
