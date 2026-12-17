import 'dart:async';
import 'dart:math';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'config.dart';
import 'desk.dart';
import 'kit.dart';

/// The buttons of one page, as the phone shows them. Drag one to move it, or press Alt and an arrow key.
/// Sizes and speeds are the ones of the desktop editor in design/prototypes.
class ButtonGrid extends StatefulWidget {
  const ButtonGrid(this.desk, {super.key});
  final Desk desk;

  @override
  State<ButtonGrid> createState() => _ButtonGridState();
}

class _ButtonGridState extends State<ButtonGrid> {
  static const _columns = 3, _rows = 2, _gap = 18.0, _pad = 28.0;
  static const _radius = 28.0;
  static const _dragAfter = 6.0; // pixels
  static const _lifted = 1.06, _aside = .96;
  static const _tiltPerPixel = .8, _tiltMost = 7.0; // degrees

  late List<String> _order = _ids();
  String? _pressed, _held, _dropped;
  int _from = 0;
  Offset _start = Offset.zero, _moved = Offset.zero;
  double _tilt = 0;
  Timer? _level, _land;
  Size _cell = Size.zero;

  Desk get _desk => widget.desk;
  List<String> _ids() => [for (final b in _desk.buttons) b.id];
  List<String> _last = const [];

  @override
  void didUpdateWidget(ButtonGrid old) {
    super.didUpdateWidget(old);
    // A new order is followed, but not the old one that is still on its way while a move is saved.
    final now = _ids();
    if (_same(now, _last)) return;
    _last = now;
    _order = now;
    if (!now.contains(_held)) _held = null;
  }

  @override
  void initState() {
    super.initState();
    _last = _ids();
  }

  @override
  void dispose() {
    _level?.cancel();
    _land?.cancel();
    super.dispose();
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length && a.indexed.every((x) => x.$2 == b[x.$1]);

  Offset _place(int slot) => Offset(
    slot % _columns * (_cell.width + _gap),
    slot ~/ _columns * (_cell.height + _gap),
  );

  void _drag(PointerMoveEvent e) {
    final id = _pressed;
    if (id == null) return;
    final by = e.position - _start;
    if (_held == null) {
      if (by.distance < _dragAfter) return;
      _held = id;
      _from = _order.indexOf(id);
      _desk.choose(id);
    }
    final col = (_from % _columns + by.dx / (_cell.width + _gap)).round().clamp(
      0,
      _columns - 1,
    );
    final row = (_from ~/ _columns + by.dy / (_cell.height + _gap))
        .round()
        .clamp(0, _rows - 1);
    setState(() {
      _moved = by;
      _tilt = (e.delta.dx * _tiltPerPixel).clamp(-_tiltMost, _tiltMost);
      _put(id, min(row * _columns + col, _order.length - 1));
    });
    _level?.cancel();
    _level = Timer(Motion.level, () => setState(() => _tilt = 0));
  }

  void _put(String id, int at) => _order = [..._order]
    ..remove(id)
    ..insert(at, id);

  void _drop() {
    _pressed = null;
    final id = _held;
    if (id == null) return;
    _level?.cancel();
    _land?.cancel();
    setState(() {
      _held = null;
      _dropped = id;
      _tilt = 0;
    });
    _land = Timer(Motion.drop, () => setState(() => _dropped = null));
    _save();
  }

  void _step(String id, int by) {
    final to = _order.indexOf(id) + by;
    if (to < 0 || to >= _order.length) return;
    setState(() => _put(id, to));
    _save();
  }

  Future<void> _save() async {
    if (_same(_order, _last)) return;
    final page = _desk.page;
    await _desk.move(_order);
    if (!mounted || page != _desk.page) return;
    // If it was refused, the buttons go back.
    setState(() => _order = _last = _ids());
  }

  @override
  Widget build(BuildContext context) {
    final lit = _desk.look == Look.lit;
    final keys = lit ? DeckTheme.deskDark : DeckTheme.blocksLight;
    final ground = lit ? const Color(0xFF0A0B0D) : keys.background;
    final still = MediaQuery.disableAnimationsOf(context);
    final buttons = [..._desk.buttons]
      ..sort((a, b) => _height(a.id) - _height(b.id));
    return AnimatedContainer(
      duration: Motion.fade,
      padding: const EdgeInsets.all(_pad),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(26),
      ),
      child: LayoutBuilder(
        builder: (_, box) {
          _cell = Size(
            (box.maxWidth - _gap * (_columns - 1)) / _columns,
            (box.maxHeight - _gap * (_rows - 1)) / _rows,
          );
          final free = buttons.length < _columns * _rows;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (_held case final id?)
                Positioned.fromRect(
                  rect: _place(_order.indexOf(id)) & _cell,
                  child: const CustomPaint(
                    painter: Dashes(Color(0xFF7A808C), _radius, width: 3),
                  ),
                ),
              if (free)
                Positioned.fromRect(
                  rect: _place(buttons.length) & _cell,
                  child: _add(keys),
                ),
              for (final b in buttons) _key(keys, b, still),
            ],
          );
        },
      ),
    );
  }

  int _height(String id) => id == _held
      ? 2
      : id == _dropped
      ? 1
      : 0;

  Widget _add(DeckTheme t) => Press(
    onTap: _desk.fresh == null ? _desk.addButton : null,
    radius: _radius,
    child: CustomPaint(
      painter: Dashes(t.dashes, _radius),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          DeckIcon('plus', size: 44, color: t.muted),
          Text(
            'Add a button',
            maxLines: 1,
            style: t.style(18, weight: 600, color: t.muted),
          ),
        ],
      ),
    ),
  );

  Widget _key(DeckTheme t, Spec b, bool still) {
    final held = _held == b.id, look = t.key(b.color);
    final at = held
        ? _place(_from) + _moved
        : _place(max(0, _order.indexOf(b.id)));
    final chosen = b.id == _desk.chosen && !held;
    return AnimatedPositioned(
      key: ValueKey(b.id),
      duration: held || still ? Duration.zero : Motion.drop,
      curve: Motion.spring,
      left: at.dx,
      top: at.dy,
      width: _cell.width,
      height: _cell.height,
      child: CallbackShortcuts(
        bindings: {
          for (final (k, by) in const [
            (LogicalKeyboardKey.arrowLeft, -1),
            (LogicalKeyboardKey.arrowRight, 1),
            (LogicalKeyboardKey.arrowUp, -_columns),
            (LogicalKeyboardKey.arrowDown, _columns),
          ])
            SingleActivator(k, alt: true): () => _step(b.id, by),
        },
        child: Listener(
          onPointerDown: (e) {
            if (e.buttons != kPrimaryButton) return;
            _pressed = b.id;
            _start = e.position;
          },
          onPointerMove: _drag,
          onPointerUp: (_) => _drop(),
          onPointerCancel: (_) => _drop(),
          child: AnimatedRotation(
            turns: held && !still ? _tilt / 360 : 0,
            duration: Motion.tilt,
            curve: Curves.easeOut,
            child: AnimatedScale(
              scale: still || _held == null
                  ? 1
                  : held
                  ? _lifted
                  : _aside,
              duration: Motion.grab,
              curve: Motion.spring,
              child: Press(
                onTap: () => _desk.choose(b.id),
                radius: _radius,
                selected: chosen,
                child: CustomPaint(
                  foregroundPainter: chosen
                      ? Ring(t.text, _radius, away: 5, width: 4)
                      : null,
                  child: AnimatedContainer(
                    duration: Motion.fade,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: look.fill,
                      borderRadius: BorderRadius.circular(_radius),
                      boxShadow: [if (held) t.lift],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 12,
                      children: [
                        DeckIcon(b.icon, size: 52, color: look.icon),
                        Text(
                          b.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.style(18, weight: 600, color: look.ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
