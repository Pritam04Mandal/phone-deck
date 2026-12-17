import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import 'deck_key.dart';
import 'motion.dart';
import 'theme.dart';

/// One page of keys. Hold a key to lift it, then drag it to a new place.
class Keypad extends StatefulWidget {
  const Keypad({
    super.key,
    required this.buttons,
    required this.state,
    required this.onPress,
    required this.onMoved,
    this.onLift,
    this.ready = true,
    this.arrival = 0,
    this.arriveNow = false,
    this.columns = 3,
    this.tall = false,
  });

  final List<DeckButton> buttons;
  final KeyState Function(String id) state;
  final void Function(String id) onPress;
  final void Function(List<String> ids) onMoved;
  final VoidCallback? onLift;
  final bool ready;

  /// The keys come in one after another each time this changes, or at once with [arriveNow].
  final int arrival;
  final bool arriveNow;
  final int columns;

  /// Fills the height instead of keeping the drawn shape.
  final bool tall;

  @override
  State<Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<Keypad> with SingleTickerProviderStateMixin {
  static const _rows = 2;
  static const _shape = 125 / 110; // height to width of a drawn key

  late final _arrive = AnimationController(
    vsync: this,
    duration: Motion.arrive + Motion.arriveNext * 5,
    value: 1,
  );
  late List<String> _order = _ids();
  String? _held, _dropped;
  int _from = 0;
  Offset _moved = Offset.zero;
  double _tilt = 0, _lastX = 0;
  Timer? _level, _land;
  Size _cell = Size.zero;

  List<String> _ids() => [for (final b in widget.buttons) b.id];

  @override
  void initState() {
    super.initState();
    if (widget.arriveNow) _arrive.forward(from: 0);
  }

  @override
  void didUpdateWidget(Keypad old) {
    super.didUpdateWidget(old);
    if (_held == null || widget.buttons.length != _order.length) {
      _held = null;
      _order = _ids();
    }
    if (!widget.ready) _held = null;
    if (old.arrival != widget.arrival) _arrive.forward(from: 0);
  }

  @override
  void dispose() {
    _level?.cancel();
    _land?.cancel();
    _arrive.dispose();
    super.dispose();
  }

  Offset _place(int slot) {
    final gap = DeckTheme.of(context).gap;
    return Offset(
      slot % widget.columns * (_cell.width + gap),
      slot ~/ widget.columns * (_cell.height + gap),
    );
  }

  void _lift(String id) {
    if (!widget.ready) return;
    Buzz.lift();
    widget.onLift?.call();
    setState(() {
      _held = id;
      _from = _order.indexOf(id);
      _moved = Offset.zero;
      _lastX = _tilt = 0;
    });
  }

  void _drag(LongPressMoveUpdateDetails d) {
    final id = _held;
    if (id == null) return;
    final gap = DeckTheme.of(context).gap;
    final by = d.offsetFromOrigin, cols = widget.columns;
    final col = (_from % cols + by.dx / (_cell.width + gap)).round().clamp(
      0,
      cols - 1,
    );
    final row = (_from ~/ cols + by.dy / (_cell.height + gap)).round().clamp(
      0,
      (_order.length - 1) ~/ cols,
    );
    final to = min(row * cols + col, _order.length - 1);
    setState(() {
      if (to != _order.indexOf(id)) {
        Buzz.move();
        _order = [..._order]
          ..remove(id)
          ..insert(to, id);
      }
      _moved = by;
      _tilt = ((by.dx - _lastX) * Motion.tiltPerPixel).clamp(
        -Motion.tiltMost,
        Motion.tiltMost,
      );
      _lastX = by.dx;
    });
    _level?.cancel();
    _level = Timer(Motion.level, () => setState(() => _tilt = 0));
  }

  void _drop() {
    final id = _held;
    if (id == null) return;
    Buzz.drop();
    _level?.cancel();
    setState(() {
      _held = null;
      _dropped = id;
      _tilt = 0;
    });
    _land?.cancel();
    _land = Timer(Motion.drop, () => setState(() => _dropped = null));
    _tell();
  }

  void _tell() {
    if (!_same(_order, _ids())) widget.onMoved(_order);
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (final (i, x) in a.indexed) x == b[i]].every((x) => x);

  /// For screen readers, which cannot drag.
  void _step(String id, int by) {
    final to = _order.indexOf(id) + by;
    if (to < 0 || to >= _order.length) return;
    setState(
      () => _order = [..._order]
        ..remove(id)
        ..insert(to, id),
    );
    _tell();
  }

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width =
            (box.maxWidth - t.gap * (widget.columns - 1)) / widget.columns;
        final most = (box.maxHeight - t.gap * (_rows - 1)) / _rows;
        _cell = Size(width, widget.tall ? most : min(most, width * _shape));
        final held = _held;
        // The key being moved is drawn last, so it is above the others.
        final shown = [...widget.buttons]
          ..sort((a, b) => _height(a.id) - _height(b.id));
        return Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedOpacity(
              key: const ValueKey('landing place'),
              opacity: held == null ? 0 : 1,
              duration: Motion.colour,
              child: Transform.translate(
                offset: held == null
                    ? Offset.zero
                    : _place(_order.indexOf(held)),
                child: CustomPaint(
                  size: _cell,
                  painter: Dashes(t.dashes, t.radius),
                ),
              ),
            ),
            for (final b in shown) _key(t, b, still),
          ],
        );
      },
    );
  }

  int _height(String id) => id == _held
      ? 2
      : id == _dropped
      ? 1
      : 0;

  Widget _key(DeckTheme t, DeckButton b, bool still) {
    final slot = max(0, _order.indexOf(b.id)), held = _held == b.id;
    final at = held ? _place(_from) + _moved : _place(slot);
    return AnimatedPositioned(
      key: ValueKey(b.id),
      duration: held || still ? Duration.zero : Motion.drop,
      curve: Motion.spring,
      left: at.dx,
      top: at.dy,
      width: _cell.width,
      height: _cell.height,
      child: Semantics(
        customSemanticsActions: {
          if (slot > 0)
            const CustomSemanticsAction(label: 'Move back'): () =>
                _step(b.id, -1),
          if (slot < _order.length - 1)
            const CustomSemanticsAction(label: 'Move forward'): () =>
                _step(b.id, 1),
        },
        child: RawGestureDetector(
          excludeFromSemantics: true,
          gestures: {
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(duration: Motion.hold),
                  (r) => r
                    ..onLongPressStart = ((_) => _lift(b.id))
                    ..onLongPressMoveUpdate = _drag
                    ..onLongPressEnd = ((_) => _drop())
                    ..onLongPressCancel = _drop,
                ),
          },
          child: AnimatedRotation(
            turns: held && !still ? _tilt / 360 : 0,
            duration: Motion.tilt,
            curve: Curves.easeOut,
            child: AnimatedBuilder(
              animation: _arrive,
              builder: (_, child) => _arriving(slot, still, child!),
              child: DeckKey(
                button: b,
                state: widget.state(b.id),
                ready: widget.ready,
                lift: held
                    ? Lift.held
                    : _held == null
                    ? Lift.none
                    : Lift.aside,
                onPress: () => widget.onPress(b.id),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _arriving(int slot, bool still, Widget child) {
    final now = _arrive.value * _arrive.duration!.inMilliseconds;
    final start = still ? 0 : slot * Motion.arriveNext.inMilliseconds;
    final t = ((now - start) / Motion.arrive.inMilliseconds).clamp(0.0, 1.0);
    final v = Motion.spring.transform(t);
    return Opacity(
      opacity: (Motion.arriveOpacity + (1 - Motion.arriveOpacity) * v).clamp(
        0,
        1,
      ),
      child: Transform.scale(
        scale: still ? 1 : Motion.arriveScale + (1 - Motion.arriveScale) * v,
        child: child,
      ),
    );
  }
}

/// A dashed outline, such as the place where a lifted key will land.
class Dashes extends CustomPainter {
  const Dashes(this.color, this.radius, {this.width = 2});
  final Color color;
  final double radius, width;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(width / 2),
      Radius.circular(radius - width / 2),
    );
    final line = (Path()..addRRect(box)).computeMetrics().first;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final n = (line.length / 10).round(), step = line.length / n;
    for (var i = 0; i < n; i++) {
      canvas.drawPath(line.extractPath(i * step, i * step + step * .6), paint);
    }
  }

  @override
  bool shouldRepaint(Dashes old) => old.color != color || old.radius != radius;
}
