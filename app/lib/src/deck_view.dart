import 'dart:async';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'models.dart';
import 'settings.dart';

/// The buttons and live tiles, from design/screens 04 and 05. Without tiles the keys get their room.
class DeckView extends StatefulWidget {
  const DeckView(this.c, this.s, {super.key});
  final DeckConnection c;
  final Settings s;

  @override
  State<DeckView> createState() => _DeckViewState();
}

class _DeckViewState extends State<DeckView>
    with SingleTickerProviderStateMixin {
  late final _slider = PageSlider(
    vsync: this,
    page: widget.c.page.clamp(0, _count - 1),
    count: _count,
    onChanged: (i) => widget.c.page = i,
  );
  late final bool _arriveNow = widget.c.arrivals != widget.c.arrived;
  String? _note; // about moving a button, for a moment
  Timer? _noteEnds;

  int get _count =>
      widget.c.deck!.pages.isEmpty ? 1 : widget.c.deck!.pages.length;

  @override
  void didUpdateWidget(DeckView old) {
    super.didUpdateWidget(old);
    if (_slider.count == _count) return;
    _slider.count = _count;
    _slider.go(_slider.page, still: true);
  }

  @override
  void dispose() {
    _noteEnds?.cancel();
    _slider.dispose();
    super.dispose();
  }

  void _say(String? s) {
    _noteEnds?.cancel();
    setState(() => _note = s);
    if (s != null) {
      _noteEnds = Timer(
        const Duration(milliseconds: 1200),
        () => setState(() => _note = null),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.c.arrived = widget.c.arrivals;
    final t = DeckTheme.of(context);
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    if (widget.s.tiles && widget.c.deck!.tiles) {
      // Tiles have a fixed size, so very large text can only grow part of the way in them.
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Builder(
          builder: (_) => switch ((t.lit, wide)) {
            (true, false) => _litTallLive(t),
            (true, true) => _litWideLive(t),
            (false, false) => _blocksTallLive(t),
            (false, true) => _blocksWideLive(t),
          },
        ),
      );
    }
    return switch ((t.lit, wide)) {
      (true, false) => _litTall(t),
      (true, true) => _litWide(t),
      (false, false) => _blocksTall(t),
      (false, true) => _blocksWide(t),
    };
  }

  // ---- layouts

  Widget _litTall(DeckTheme t) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: _nameAndLine(t)),
            const SizedBox(width: 12),
            _usb(t),
            const SizedBox(width: 8),
            _settings(48),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(child: _keys(t)),
        if (_count > 1) ...[const SizedBox(height: 12), _tabs()],
      ],
    ),
  );

  Widget _litWide(DeckTheme t) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        SizedBox(
          width: 264,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _nameAndLine(t, lines: 3),
              const SizedBox(height: 8),
              _usb(t),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: _count > 1 ? _tabs() : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 8),
                  _settings(54),
                ],
              ),
            ],
          ),
        ),
        SizedBox(width: t.gap),
        Expanded(child: _keys(t, tall: true, spill: t.gap)),
      ],
    ),
  );

  Widget _blocksTall(DeckTheme t) => Padding(
    padding: const EdgeInsets.all(18),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: _computer(t)),
            const SizedBox(width: 8),
            _settings(56),
          ],
        ),
        SizedBox(height: t.gap),
        Expanded(child: _keys(t)),
        SizedBox(height: t.gap),
        _statusTile(t, 88),
        if (_count > 1) ...[SizedBox(height: t.gap), _tabs()],
      ],
    ),
  );

  Widget _blocksWide(DeckTheme t) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: _computer(t)),
            SizedBox(width: t.gap),
            if (_count > 1) ...[
              Expanded(child: _tabs()),
              SizedBox(width: t.gap),
            ],
            _settings(52),
          ],
        ),
        SizedBox(height: t.gap),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: _statusTile(t, null)),
              SizedBox(width: t.gap),
              Expanded(flex: 5, child: _keys(t, tall: true, spill: t.gap)),
            ],
          ),
        ),
      ],
    ),
  );

  // ---- layouts with live tiles

  Widget _litTallLive(DeckTheme t) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: _nameAndLine(t)),
            const SizedBox(width: 12),
            _usb(t),
            const SizedBox(width: 8),
            _settings(48),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _Grid(3, 4, [
            _Cell(0, 1, 3, 2, _keys(t, tall: true)),
            _Cell(0, 0, 2, 1, _dim(_song())),
            _Cell(2, 0, 1, 1, _dim(_cpu())),
            _Cell(0, 3, 2, 1, _dim(_boxes())),
            _Cell(2, 3, 1, 1, _dim(_mic())),
          ]),
        ),
        const SizedBox(height: 12),
        SizedBox(height: 56, child: _dim(_volume())),
        if (_count > 1) ...[const SizedBox(height: 12), _tabs()],
      ],
    ),
  );

  Widget _litWideLive(DeckTheme t) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        SizedBox(
          width: 264,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _nameAndLine(t)),
                  const SizedBox(width: 12),
                  _usb(t),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _dim(_song())),
              const SizedBox(height: 12),
              SizedBox(height: 56, child: _dim(_volume())),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _count > 1 ? _tabs() : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 8),
                  _settings(54),
                ],
              ),
            ],
          ),
        ),
        SizedBox(width: t.gap),
        Expanded(
          child: _Grid(4, 3, [
            // Six keys fill the first row and half of the second. The gauges take the rest of it.
            _Cell(0, 0, 4, 2, _keys(t, tall: true, spill: t.gap, columns: 4)),
            _Cell(2, 1, 1, 1, _dim(_cpu())),
            _Cell(
              3,
              1,
              1,
              1,
              _dim(
                GaugeTile(
                  'Memory %',
                  value: widget.c.live?.memory,
                  color: GaugeTile.memory,
                ),
              ),
            ),
            _Cell(0, 2, 3, 1, _dim(_boxes())),
            _Cell(3, 2, 1, 1, _dim(_mic())),
          ]),
        ),
      ],
    ),
  );

  Widget _blocksTallLive(DeckTheme t) => Padding(
    padding: const EdgeInsets.all(18),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: _computer(t)),
            const SizedBox(width: 8),
            _settings(56),
          ],
        ),
        SizedBox(height: t.gap),
        Expanded(
          child: _Grid(4, 6, [
            _Cell(1, 2, 3, 2, _keys(t, tall: true, spill: t.gap)),
            _Cell(0, 0, 2, 2, _dim(_load())),
            _Cell(2, 0, 2, 2, _dim(_song())),
            _Cell(0, 2, 1, 2, _dim(_volume(upright: true))),
            _Cell(0, 4, 2, 2, _dim(_boxes())),
            _Cell(2, 4, 2, 1, _dim(_mic(across: true))),
            _Cell(2, 5, 2, 1, _statusTile(t, null, lines: 3)),
          ]),
        ),
        if (_count > 1) ...[SizedBox(height: t.gap), _tabs()],
      ],
    ),
  );

  Widget _blocksWideLive(DeckTheme t) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: _computer(t)),
            SizedBox(width: t.gap),
            if (_count > 1) ...[
              Expanded(child: _tabs()),
              SizedBox(width: t.gap),
            ],
            _settings(52),
          ],
        ),
        SizedBox(height: t.gap),
        Expanded(
          child: _Grid(7, 3, [
            _Cell(4, 0, 3, 2, _keys(t, tall: true, spill: t.gap)),
            _Cell(0, 0, 2, 2, _dim(_load())),
            _Cell(2, 0, 2, 2, _dim(_song())),
            _Cell(0, 2, 2, 1, _dim(_volume())),
            _Cell(2, 2, 2, 1, _dim(_boxes(short: true))),
            _Cell(4, 2, 1, 1, _dim(_mic())),
            _Cell(5, 2, 2, 1, _statusTile(t, null, lines: 2)),
          ]),
        ),
      ],
    ),
  );

  // ---- live tiles

  /// Like the keys, tiles wait while the link is down.
  Widget _dim(Widget tile) => IgnorePointer(
    ignoring: !widget.c.online,
    child: AnimatedOpacity(
      duration: Motion.fade,
      opacity: widget.c.online ? 1 : Motion.waitOpacity,
      child: tile,
    ),
  );

  Widget _cpu() =>
      GaugeTile('CPU %', value: widget.c.live?.cpu, color: GaugeTile.cpu);

  Widget _load() => LoadTile(
    os: widget.c.deck!.os,
    cpu: widget.c.live?.cpu,
    memory: widget.c.live?.memory,
  );

  Widget _song() {
    final live = widget.c.live, song = live?.song;
    return SongTile(
      title: live == null ? '' : song?.title,
      artist: song?.artist ?? '',
      playing: song?.playing ?? false,
      onToggle: widget.c.togglePlay,
    );
  }

  Widget _boxes({bool short = false}) => ContainersTile(
    boxes: widget.c.live?.boxes,
    running: widget.c.live?.running ?? 0,
    short: short,
  );

  Widget _mic({bool across = false}) => MicTile(
    muted: widget.c.live?.micMuted,
    onToggle: widget.c.toggleMic,
    across: across,
  );

  Widget _volume({bool upright = false}) => VolumeTile(
    level: widget.c.live?.volume,
    muted: widget.c.live?.volumeMuted ?? false,
    onChanged: widget.c.setVolume,
    upright: upright,
  );

  // ---- parts

  Widget _settings(double size) => RoundButton(
    'settings',
    label: 'Settings',
    size: size,
    onPress: () => widget.s.open(Panel.settings),
  );

  Widget _usb(DeckTheme t) {
    final color = widget.c.online ? t.good : t.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DeckIcon('usb', size: 22, color: color),
        const SizedBox(width: 6),
        Text('USB', style: t.style(15, weight: 600, color: color)),
      ],
    );
  }

  Widget _nameAndLine(DeckTheme t, {int lines = 1}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        widget.c.deck!.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.style(30, weight: 700, height: 1.1),
      ),
      const SizedBox(height: 2),
      _line(
        // One line in portrait, so a long one cannot move the keys under the finger.
        (bad) => t.style(15, color: bad ? t.bad : t.good),
        lines,
      ),
    ],
  );

  /// Where Lit keys shows the name as text, Colour blocks shows it as the chosen computer.
  Widget _computer(DeckTheme t) => Container(
    height: 56,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: t.track,
      borderRadius: BorderRadius.circular(28),
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: t.main.fill,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          DeckIcon('usb', size: 20, color: t.main.ink),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.c.deck!.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.style(15, weight: 600, color: t.main.ink),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _statusTile(DeckTheme t, double? height, {int? lines}) =>
      ConstrainedBox(
        constraints: BoxConstraints(minHeight: height ?? 0),
        child: Tile(
          color: t.status.fill,
          padding: EdgeInsets.symmetric(
            horizontal: 18,
            vertical: lines == null ? 14 : 6,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: height == null ? null : 1,
            child: _line(
              (_) => t.style(17, weight: 600, height: 1.2, color: t.status.ink),
              lines ?? (height == null ? 5 : 2),
            ),
          ),
        ),
      );

  Widget _line(TextStyle Function(bool bad) style, int lines) {
    final c = widget.c, last = c.last, running = c.running;
    final waiting = c.confirming;
    final (text, bad) = switch (null) {
      _ when !c.online => ('Connecting', false),
      _ when _note != null => (_note!, false),
      _ when c.trouble != null => (c.trouble!, true),
      _ when c.notice != null => (c.notice!, true),
      _ when waiting => ('Tap again to run', true),
      _ when running != null => ('$running…', false),
      _ when last != null => ('${last.button.label}: ${last.line}', !last.ok),
      _ => ('${c.deck!.os}, ready', false),
    };
    final opens =
        c.online &&
        c.notice == null &&
        !waiting &&
        running == null &&
        last != null;
    return Semantics(
      button: opens,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: opens ? () => c.openResult(last.button.id) : null,
        child: StatusLine(text, style: style(bad), lines: lines),
      ),
    );
  }

  Widget _tabs() => PillTabs(
    labels: [for (final p in widget.c.deck!.pages) p.name],
    at: _slider.at,
    onPick: (i) =>
        _slider.go(i, still: MediaQuery.disableAnimationsOf(context)),
  );

  Widget _keys(
    DeckTheme t, {
    bool tall = false,
    double spill = 18,
    int columns = 3,
  }) {
    final c = widget.c;
    return SwipePages(
      slider: _slider,
      spill: spill,
      pages: [
        for (final (i, DeckPage p) in c.deck!.pages.indexed)
          Keypad(
            key: ValueKey(i),
            buttons: p.buttons,
            state: c.keyState,
            onPress: c.press,
            onLift: () => _say('Drag to move'),
            onMoved: (ids) {
              _say('Moved');
              c.reorder(i, ids);
            },
            ready: c.online,
            arrival: c.arrivals,
            arriveNow: _arriveNow,
            tall: tall,
            columns: columns,
          ),
      ],
    );
  }
}

/// A tile and the cells it covers.
class _Cell {
  const _Cell(this.col, this.row, this.cols, this.rows, this.child);
  final int col, row, cols, rows;
  final Widget child;
}

/// Equal cells that fill the space. Later cells are drawn above earlier ones.
class _Grid extends StatelessWidget {
  const _Grid(this.cols, this.rows, this.cells);
  final int cols, rows;
  final List<_Cell> cells;

  @override
  Widget build(BuildContext context) {
    final gap = DeckTheme.of(context).gap;
    return LayoutBuilder(
      builder: (_, box) {
        final w = (box.maxWidth + gap) / cols, h = (box.maxHeight + gap) / rows;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final c in cells)
              Positioned(
                left: c.col * w,
                top: c.row * h,
                width: c.cols * w - gap,
                height: c.rows * h - gap,
                child: c.child,
              ),
          ],
        );
      },
    );
  }
}
