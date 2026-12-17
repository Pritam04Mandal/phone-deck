import 'dart:math';

import 'package:flutter/widgets.dart';

import 'deck_icon.dart';
import 'deck_key.dart';
import 'motion.dart';
import 'pieces.dart';
import 'theme.dart';

/// The live tiles of design/screens 04 and 05. A missing value is drawn as a dash or "Not available".
const _none = 'Not available';

bool _still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// The surface of a tile. Lit tiles have a thin light edge on top.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.color,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return AnimatedContainer(
      duration: Motion.fade,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color ?? t.surface,
        borderRadius: BorderRadius.circular(t.radius),
      ),
      child: CustomPaint(
        painter: t.lit ? Bevel(radius: t.radius, light: .1) : null,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Glides from the old number to the new one.
class _Glide extends StatelessWidget {
  const _Glide(this.value, this.builder);
  final int value;
  final Widget Function(double v) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(end: value.toDouble()),
    duration: _still(context) ? Duration.zero : Motion.glide,
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => builder(v),
  );
}

/// A percentage inside a ring. Lit keys only.
class GaugeTile extends StatelessWidget {
  const GaugeTile(
    this.label, {
    super.key,
    required this.value,
    required this.color,
  });

  final String label;
  final int? value;
  final Color color;

  static const cpu = Color(0xFFFFB020), memory = Color(0xFF19C5DB);

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Semantics(
      label: '$label, ${value ?? _none}',
      excludeSemantics: true,
      child: _Panel(
        padding: const EdgeInsets.all(8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                _Glide(
                  value ?? 0,
                  (v) => CustomPaint(
                    size: const Size.square(76),
                    painter: _Gauge(
                      v / 100,
                      color,
                      t.dark
                          ? const Color(0xFF343841)
                          : const Color(0xFFDCE0E7),
                    ),
                    child: SizedBox.square(
                      dimension: 76,
                      child: Center(
                        child: Text(
                          value == null ? '–' : '${v.round()}',
                          textScaler: TextScaler.noScaling,
                          style: t.style(22, weight: 700, height: 1),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(label, style: t.style(14, color: t.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Gauge extends CustomPainter {
  const _Gauge(this.part, this.color, this.track);
  final double part;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 60;
    final ring = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 24 * unit,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 * unit
      ..color = track;
    canvas.drawOval(ring, paint);
    if (part > 0) {
      canvas.drawArc(
        ring,
        -pi / 2,
        2 * pi * min(part, 1),
        false,
        paint
          ..color = color
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Gauge old) =>
      old.part != part || old.color != color || old.track != track;
}

/// CPU and memory together. Colour blocks only.
class LoadTile extends StatelessWidget {
  const LoadTile({super.key, required this.os, this.cpu, this.memory});
  final String os;
  final int? cpu, memory;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final ink = t.waiting.ink;
    return _Panel(
      color: t.waiting.fill,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  os,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.style(16, weight: 600, color: ink),
                ),
              ),
              DeckIcon('usb', color: ink),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: _Glide(
                  cpu ?? 0,
                  (v) => Text(
                    cpu == null ? '–' : '${v.round()}%',
                    textScaler: TextScaler.noScaling,
                    style: t.style(
                      66,
                      weight: 700,
                      height: .9,
                      spacing: -2.6,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              memory == null ? 'CPU' : 'CPU, $memory% memory',
              style: t.style(15, weight: 600, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// What is playing, with play and pause.
class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.title,
    required this.artist,
    required this.playing,
    required this.onToggle,
  });

  /// Null when the computer cannot tell, and empty when nothing is open.
  final String? title;
  final String artist;
  final bool playing;
  final VoidCallback? onToggle;

  bool get _open => title?.isNotEmpty ?? false;
  String get _title => title == null
      ? _none
      : _open
      ? title!
      : 'Nothing playing';

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return t.lit ? _lit(context, t) : _blocks(context, t);
  }

  Widget _texts(
    DeckTheme t,
    double size,
    int weight,
    Color ink,
    Color soft, {
    int lines = 1,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _title,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: t.style(size, weight: weight, color: ink, height: 1.2),
      ),
      if (artist.isNotEmpty)
        Text(
          artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.style(
            14,
            weight: t.lit ? 500 : 600,
            color: soft,
            height: 1.2,
          ),
        ),
    ],
  );

  Widget _button(Size size, Paint2 paint) => Springy(
    label: playing ? 'Pause' : 'Play',
    onTap: onToggle == null
        ? null
        : () {
            Buzz.press();
            onToggle!();
          },
    child: Container(
      width: size.width,
      height: size.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: paint.fill,
        borderRadius: BorderRadius.circular(size.height / 2),
      ),
      child: CustomPaint(
        size: const Size.square(20),
        painter: _PlayMark(playing, paint.ink),
      ),
    ),
  );

  Widget _lit(BuildContext context, DeckTheme t) {
    final scaler = MediaQuery.textScalerOf(context);
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final texts = _texts(t, 18, 600, t.text, t.muted);
          final button = _button(const Size(64, 44), t.main);
          // The button goes beside the text when there is no room under it.
          final under =
              box.maxHeight >=
              48 + (scaler.scale(18) + scaler.scale(14)) * 1.2 + 2;
          return Row(
            children: [
              SizedBox.square(
                dimension: min(76, box.maxHeight),
                child: FittedBox(child: _Cover(playing)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: under && _open
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [texts, const SizedBox(height: 4), button],
                      )
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: texts,
                          ),
                        ),
                      ),
              ),
              if (!under && _open) ...[const SizedBox(width: 8), button],
            ],
          );
        },
      ),
    );
  }

  Widget _blocks(BuildContext context, DeckTheme t) {
    final paint = t.alarm;
    return _Panel(
      color: paint.fill,
      child: LayoutBuilder(
        builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          // The record ends 114 below the top edge. In a low tile it shrinks, so it never covers the text.
          final free = box.maxHeight - 22 - scaler.scale(14) * 1.2;
          final line = scaler.scale(18) * 1.2;
          final lines = free - 2 * line >= 85 ? 2 : 1;
          final size = ((free - lines * line) / 114).clamp(.3, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                right: -24 * size,
                top: -42 * size,
                width: 156 * size,
                height: 156 * size,
                child: FittedBox(child: _Record(playing)),
              ),
              Positioned(
                left: 18,
                right: _open ? 64 : 18,
                bottom: 18,
                child: _texts(t, 18, 700, paint.ink, paint.ink, lines: lines),
              ),
              if (_open)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: _button(
                    const Size.square(48),
                    const Paint2(Color(0xFFFFFFFF), Color(0xFF14151A)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PlayMark extends CustomPainter {
  const _PlayMark(this.playing, this.color);
  final bool playing;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()..color = color;
    if (playing) {
      canvas.drawRect(const Rect.fromLTWH(6, 4, 4, 16), paint);
      canvas.drawRect(const Rect.fromLTWH(14, 4, 4, 16), paint);
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(7, 4)
          ..lineTo(20, 12)
          ..lineTo(7, 20)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PlayMark old) =>
      old.playing != playing || old.color != color;
}

/// Repeats while the music plays, stops where it is when it pauses, and never starts without motion.
class _WhilePlaying extends StatefulWidget {
  const _WhilePlaying({
    required this.playing,
    required this.lap,
    required this.size,
    required this.painter,
  });
  final bool playing;
  final Duration lap;
  final Size size;
  final CustomPainter Function(Animation<double> at) painter;

  @override
  State<_WhilePlaying> createState() => _WhilePlayingState();
}

class _WhilePlayingState extends State<_WhilePlaying>
    with SingleTickerProviderStateMixin {
  late final _at = AnimationController(vsync: this, duration: widget.lap);

  void _follow() {
    final go = widget.playing && !_still(context);
    if (go == _at.isAnimating) return;
    go ? _at.repeat() : _at.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(_WhilePlaying old) {
    super.didUpdateWidget(old);
    _follow();
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: widget.size, painter: widget.painter(_at)),
  );
}

/// The sunset from the design, with sound bars.
class _Cover extends StatelessWidget {
  const _Cover(this.playing);
  final bool playing;

  @override
  Widget build(BuildContext context) => _WhilePlaying(
    playing: playing,
    lap: Motion.bars,
    size: const Size.square(80),
    painter: (at) => _CoverPainter(at, bars: playing),
  );
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.at, {required this.bars}) : super(repaint: at);
  final Animation<double> at;
  final bool bars;

  static Path _wave(double y, double x1, double y1, double x2, double y2) =>
      Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(x1, y1, x2, y2)
        ..quadraticBezierTo(2 * x2 - x1, 2 * y2 - y1, 80, y - 8)
        ..lineTo(80, 80)
        ..lineTo(0, 80)
        ..close();

  @override
  void paint(Canvas canvas, Size size) {
    Paint of(int c) => Paint()..color = Color(c);
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(15)),
    );
    canvas.drawPaint(of(0xFFFF5C38));
    canvas.drawCircle(const Offset(52, 30), 19, of(0xFFFFD84A));
    canvas.drawPath(_wave(56, 20, 40, 40, 54), of(0xFF7A1746));
    canvas.drawPath(_wave(70, 24, 56, 46, 66), of(0xFF2B0B3A));
    if (!bars) return;
    for (final (i, (height, beats)) in const [
      (16.0, 9), // beats in one lap, so every bar ends where it began
      (24.0, 7),
      (12.0, 10),
    ].indexed) {
      final wave = (1 - cos(2 * pi * beats * at.value)) / 2;
      final h = height * (1 - .65 * wave);
      canvas.drawRRect(
        RRect.fromLTRBR(
          10 + i * 7,
          70 - h,
          14 + i * 7,
          70,
          const Radius.circular(2),
        ),
        of(0xFFFFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.bars != bars;
}

/// A record that turns.
class _Record extends StatelessWidget {
  const _Record(this.playing);
  final bool playing;

  @override
  Widget build(BuildContext context) => _WhilePlaying(
    playing: playing,
    lap: Motion.spin,
    size: const Size.square(156),
    painter: _RecordPainter.new,
  );
}

class _RecordPainter extends CustomPainter {
  _RecordPainter(this.at) : super(repaint: at);
  final Animation<double> at;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final fill = Paint()..color = const Color(0xFF1D0500);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF5A2415);
    canvas.drawCircle(Offset.zero, 78, fill);
    canvas.drawCircle(Offset.zero, 60, line);
    canvas.drawCircle(Offset.zero, 46, line);
    canvas.drawCircle(
      Offset.zero,
      27,
      Paint()..color = const Color(0xFFFFC933),
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 22),
      2 * pi * at.value - pi / 2,
      pi / 2,
      false,
      line
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFF5C38),
    );
    canvas.drawCircle(Offset.zero, 5, fill);
  }

  @override
  bool shouldRepaint(_RecordPainter old) => false;
}

/// One container, and whether it runs.
typedef Box = ({String name, bool up});

class ContainersTile extends StatelessWidget {
  const ContainersTile({
    super.key,
    required this.boxes,
    this.running = 0,
    this.short = false,
  });

  /// Null when there is no Podman or Docker running.
  final List<Box>? boxes;
  final int running;

  /// The low version for Colour blocks in landscape.
  final bool short;

  static const _shown = 4;

  String get _summary => boxes == null
      ? _none
      : boxes!.isEmpty
      ? 'None yet'
      : running == 0
      ? 'All stopped'
      : '$running running';

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final some = [...?boxes?.take(_shown)];
    return Semantics(
      label:
          'Containers, $_summary'
          '${[for (final b in some) ', ${b.name} ${b.up ? 'running' : 'stopped'}'].join()}',
      excludeSemantics: true,
      child: t.lit
          ? _lit(context, t, some)
          : short
          ? _low(t, some)
          : _blocks(t, some),
    );
  }

  Widget _lit(BuildContext context, DeckTheme t, List<Box> some) {
    final still = _still(context);
    final on = t.dark ? const Color(0xFF2BE08A) : const Color(0xFF10B26C);
    final off = t.dark ? const Color(0xFF5B616C) : const Color(0xFFB9BFCA);
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisAlignment: some.isEmpty
            ? MainAxisAlignment.center
            : MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Containers',
                    style: t.style(14, color: t.muted, height: 1.2),
                  ),
                  Text(_summary, style: t.style(24, weight: 700, height: 1.2)),
                ],
              ),
            ),
          ),
          if (some.isNotEmpty)
            Row(
              children: [
                for (final (i, b) in some.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TweenAnimationBuilder(
                          tween: Tween<double>(end: b.up ? 1 : Motion.boxDown),
                          duration: still
                              ? Duration.zero
                              : Motion.box + Motion.boxNext * i,
                          curve: Interval(
                            i *
                                Motion.boxNext.inMilliseconds /
                                (Motion.box + Motion.boxNext * i)
                                    .inMilliseconds,
                            1,
                            curve: Motion.spring,
                          ),
                          builder: (_, v, child) => Transform.scale(
                            alignment: Alignment.centerLeft,
                            scaleX: v,
                            child: child,
                          ),
                          child: AnimatedContainer(
                            duration: Motion.boxColour,
                            height: 8,
                            decoration: BoxDecoration(
                              color: b.up ? on : off,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.style(13, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _blocks(DeckTheme t, List<Box> some) {
    final ink = t.picture.ink;
    Widget one(Box b) => Expanded(
      child: Row(
        children: [
          AnimatedContainer(
            duration: Motion.boxColour,
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: b.up ? const Color(0xFFBDEB4B) : const Color(0xFF8FA2FF),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              b.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.style(16, weight: 600, color: ink),
            ),
          ),
        ],
      ),
    );
    return _Panel(
      color: t.picture.fill,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Containers',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.style(16, weight: 600, color: ink),
          ),
          Expanded(
            child: ClipRect(
              child: Center(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    children: [
                      for (var i = 0; i < some.length; i += 2) ...[
                        if (i > 0) const SizedBox(height: 6),
                        Row(
                          children: [
                            one(some[i]),
                            const SizedBox(width: 8),
                            if (i + 1 < some.length)
                              one(some[i + 1])
                            else
                              const Spacer(),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _summary,
              style: t.style(24, weight: 700, height: 1, color: ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _low(DeckTheme t, List<Box> some) {
    final ink = t.picture.ink;
    return _Panel(
      color: t.picture.fill,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 190,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  boxes == null ? 'Containers' : _summary,
                  style: t.style(21, weight: 700, color: ink),
                ),
                Text(
                  boxes == null
                      ? _none
                      : [
                          for (final b in some)
                            if (b.up || running == 0) b.name,
                        ].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.style(14, weight: 600, color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The microphone. A press turns it off or on.
class MicTile extends StatelessWidget {
  const MicTile({
    super.key,
    required this.muted,
    required this.onToggle,
    this.across = false,
  });

  final bool? muted; // null when there is no microphone
  final VoidCallback? onToggle;
  final bool across; // the icon beside the text

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final off = muted ?? false;
    final paint = muted == null
        ? Paint2(t.surface, t.muted)
        : off
        ? (t.lit ? Paint2(t.hot.fill, t.hot.ink) : t.main)
        : (t.lit ? Paint2(t.surface, t.text) : t.done);
    final icon = SizedBox.square(
      dimension: t.lit ? 40 : (across ? 34 : 30),
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: off ? 1 : 0),
        duration: _still(context) ? Duration.zero : Motion.slash,
        curve: Curves.easeOut,
        builder: (_, v, child) =>
            CustomPaint(foregroundPainter: _Slash(v, paint.ink), child: child),
        child: DeckIcon('mic', color: paint.ink, size: t.lit ? 40 : 34),
      ),
    );
    final text = Text(
      muted == null
          ? 'No mic'
          : off
          ? 'Mic muted'
          : 'Mic live',
      maxLines: 1,
      style: t.style(
        t.lit ? 15 : (across ? 20 : 14),
        weight: t.lit ? 600 : 700,
        color: paint.ink,
      ),
    );
    return Springy(
      onTap: muted == null || onToggle == null
          ? null
          : () {
              Buzz.press();
              onToggle!();
            },
      child: _Panel(
        color: paint.fill,
        padding: EdgeInsets.symmetric(horizontal: across ? 18 : 6, vertical: 8),
        child: Align(
          alignment: across ? Alignment.centerLeft : Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Flex(
              direction: across ? Axis.horizontal : Axis.vertical,
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                SizedBox.square(
                  dimension: across
                      ? 12
                      : t.lit
                      ? 8
                      : 4,
                ),
                text,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The line through the microphone, drawn from the top.
class _Slash extends CustomPainter {
  const _Slash(this.part, this.color);
  final double part;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (part <= 0) return;
    canvas.scale(size.width / 24);
    const from = Offset(4, 3), to = Offset(20, 21);
    canvas.drawLine(
      from,
      Offset.lerp(from, to, part)!,
      Paint()
        ..color = color
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Slash old) => old.part != part || old.color != color;
}

/// The volume. It follows the finger and swells a little while held.
class VolumeTile extends StatefulWidget {
  const VolumeTile({
    super.key,
    required this.level,
    required this.muted,
    required this.onChanged,
    this.upright = false,
  });

  final int? level; // null when there are no speakers
  final bool muted;
  final ValueChanged<int>? onChanged;
  final bool upright;

  @override
  State<VolumeTile> createState() => _VolumeTileState();
}

class _VolumeTileState extends State<VolumeTile> {
  int? _finger; // the pointer that holds the slider
  int _before = 0;
  int? _sent;

  int get _level => widget.muted ? 0 : widget.level ?? 0;
  bool get _works => widget.level != null && widget.onChanged != null;

  void _set(int v) {
    if (v == _sent) return;
    _sent = v;
    widget.onChanged?.call(v);
  }

  void _follow(PointerEvent e) {
    final size = context.size!;
    final part = widget.upright
        ? 1 - e.localPosition.dy / size.height
        : e.localPosition.dx / size.width;
    _set((part * 100).round().clamp(0, 100));
  }

  void _down(PointerDownEvent e) {
    if (!_works || _finger != null) return;
    Buzz.move();
    _before = _level;
    _sent = _level;
    setState(() => _finger = e.pointer);
    _follow(e);
  }

  void _end(PointerEvent e) {
    if (e.pointer != _finger) return;
    // Android took the touch for its own gesture, so it was not meant for the volume.
    if (e is PointerCancelEvent) _set(_before);
    setState(() => _finger = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final still = _still(context), held = _finger != null;
    final swell = t.lit
        ? Motion.litGrab
        : widget.upright
        ? Motion.blocksGrab
        : Motion.blocksGrab.flipped;
    void step(int by) => widget.onChanged!((_level + by).clamp(0, 100));
    return Semantics(
      slider: true,
      label: 'Volume',
      value: widget.level == null ? _none : '$_level',
      increasedValue: '${min(_level + 5, 100)}',
      decreasedValue: '${max(_level - 5, 0)}',
      onIncrease: _works ? () => step(5) : null,
      onDecrease: _works ? () => step(-5) : null,
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: (e) {
          if (e.pointer == _finger) _follow(e);
        },
        onPointerUp: _end,
        onPointerCancel: _end,
        child: TweenAnimationBuilder(
          tween: Tween(end: held && !still ? swell : const Size(1, 1)),
          duration: Motion.grab,
          curve: Motion.spring,
          builder: (_, s, child) =>
              Transform.scale(scaleX: s!.width, scaleY: s.height, child: child),
          // Under the finger it must not lag. Changes made elsewhere glide.
          child: TweenAnimationBuilder(
            tween: Tween<double>(end: _level / 100),
            duration: held || still ? Duration.zero : Motion.fade,
            curve: Curves.easeOut,
            builder: (_, v, _) => t.lit ? _lit(t, v) : _blocks(t, v),
          ),
        ),
      ),
    );
  }

  Widget _lit(DeckTheme t, double v) {
    final words = widget.level == null
        ? 'No volume'
        : widget.muted
        ? 'Volume muted'
        : 'Volume ${widget.level}';
    Widget text(Color color) => Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Text(
          words,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.style(16, weight: 700, color: color),
        ),
      ),
    );
    return _Panel(
      child: Stack(
        fit: StackFit.expand,
        children: [
          text(widget.level == null ? t.muted : t.text),
          ClipRect(
            clipper: _Part(v),
            child: ColoredBox(color: t.main.fill, child: text(t.main.ink)),
          ),
        ],
      ),
    );
  }

  Widget _blocks(DeckTheme t, double v) {
    const ink = Color(0xFF14151A);
    final number = widget.level == null ? '–' : '$_level';
    final word = widget.muted ? 'Muted' : 'Volume';
    final up = widget.upright;
    Widget fit(String s, double size, int weight) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        s,
        style: t.style(size, weight: weight, color: ink),
      ),
    );
    return _Panel(
      color: t.dark ? const Color(0xFF9AA2B1) : const Color(0xFFC2C8D4),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: up ? Alignment.bottomCenter : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: up ? 1 : v,
              heightFactor: up ? v : 1,
              child: ColoredBox(color: t.done.fill),
            ),
          ),
          Padding(
            padding: up
                ? const EdgeInsets.symmetric(horizontal: 6, vertical: 14)
                : const EdgeInsets.symmetric(horizontal: 18),
            child: up
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [fit(number, 26, 700), fit(word, 14, 600)],
                  )
                : Row(
                    children: [
                      fit(number, 28, 700),
                      const SizedBox(width: 10),
                      Flexible(child: fit(word, 17, 700)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Part extends CustomClipper<Rect> {
  const _Part(this.part);
  final double part;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * part, size.height);

  @override
  bool shouldReclip(_Part old) => old.part != part;
}
