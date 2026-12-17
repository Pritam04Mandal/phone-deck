import 'dart:async';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'models.dart';
import 'settings.dart';

/// The buttons, from design/screens 04 and 05. The live tiles come in a later phase.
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

  Widget _statusTile(DeckTheme t, double? height) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height ?? 0),
    child: Tile(
      color: t.status.fill,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Align(
        alignment: Alignment.centerLeft,
        heightFactor: height == null ? null : 1,
        child: _line(
          (_) => t.style(17, weight: 600, height: 1.2, color: t.status.ink),
          height == null ? 5 : 2,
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

  Widget _keys(DeckTheme t, {bool tall = false, double spill = 18}) {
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
          ),
      ],
    );
  }
}
