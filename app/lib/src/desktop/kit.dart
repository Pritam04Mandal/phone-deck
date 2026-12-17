import 'dart:async';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const focusBlue = Color(0xFF2F6BFF);

/// For paused. The darker one is readable on a light window.
Color amber(DeckTheme t) =>
    t.dark ? const Color(0xFFFFB020) : const Color(0xFF8A4B00);

/// For commands and what they print.
TextStyle mono(double size, Color color, {double height = 1.4}) => TextStyle(
  fontFamily: 'Consolas',
  fontFamilyFallback: const ['Menlo', 'DejaVu Sans Mono', 'monospace'],
  fontSize: size,
  height: height,
  color: color,
);

String _two(int n) => '$n'.padLeft(2, '0');

const _months = [
  ...['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'],
  ...['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
];

String day(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// The time, with the day in front if it was not today.
String when(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final time = '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';
  return d.year == n.year && d.month == n.month && d.day == n.day
      ? time
      : '${d.day} ${_months[d.month - 1]}, ${_two(d.hour)}:${_two(d.minute)}';
}

/// The title of a screen or a part of it.
class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.detail, this.size = 32});
  final String title;
  final String? detail;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.style(size, weight: 700),
          ),
        ),
        if (detail != null) Text(detail!, style: t.style(17, color: t.muted)),
      ],
    );
  }
}

/// Anything that can be clicked, or reached with Tab and pressed with Enter or Space.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onTap,
    required this.child,
    this.radius = 14,
    this.label,
    this.selected,
    this.toggled,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double radius; // of the focus ring
  final String? label; // for screen readers, when the child has no text
  final bool? selected, toggled;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: widget.toggled == null,
      enabled: on,
      selected: widget.selected,
      toggled: widget.toggled,
      label: widget.label,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down && on && !MediaQuery.disableAnimationsOf(context)
                ? Motion.widePress
                : 1,
            duration: _down ? Motion.pressDown : Motion.pressUp,
            curve: _down ? Curves.easeOut : Motion.spring,
            child: CustomPaint(
              foregroundPainter: _focused
                  ? Ring(focusBlue, widget.radius, away: 2, width: 3)
                  : null,
              child: Opacity(opacity: on ? 1 : .45, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// A line around something, [away] from its edge.
class Ring extends CustomPainter {
  const Ring(this.color, this.radius, {this.away = 0, this.width = 2});
  final Color color;
  final double radius, away, width;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(away + width / 2),
      Radius.circular(radius + away + width / 2),
    ),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width,
  );

  @override
  bool shouldRepaint(Ring old) => old.color != color || old.radius != radius;
}

/// A surface of the window.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(28),
    this.radius = 26,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: DeckTheme.of(context).surface,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  );
}

enum Tone { main, quiet, bad }

class DeskButton extends StatelessWidget {
  const DeskButton(
    this.label, {
    super.key,
    required this.onTap,
    this.tone = Tone.quiet,
    this.height = 46,
    this.icon,
    this.bare = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Tone tone;
  final double height;
  final String? icon;
  final bool bare; // without a background

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final ink = switch (tone) {
      Tone.main => t.main.ink,
      Tone.quiet => t.text,
      Tone.bad => t.bad,
    };
    return Press(
      onTap: onTap,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: bare ? 12 : 20),
        decoration: BoxDecoration(
          color: bare
              ? null
              : tone == Tone.main
              ? t.main.fill
              : t.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              DeckIcon(icon!, size: 20, color: ink),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.style(bare ? 15 : 16, weight: 600, color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A button for something that cannot be taken back. It asks for a second click.
class SureButton extends StatefulWidget {
  const SureButton(
    this.label, {
    super.key,
    required this.onTap,
    this.height = 44,
    this.bare = true,
    this.tone = Tone.bad,
  });

  final String label;
  final VoidCallback? onTap;
  final double height;
  final bool bare;
  final Tone tone;

  @override
  State<SureButton> createState() => _SureButtonState();
}

class _SureButtonState extends State<SureButton> {
  Timer? _waiting;

  @override
  void dispose() {
    _waiting?.cancel();
    super.dispose();
  }

  void _tap() {
    final sure = _waiting != null;
    _waiting?.cancel();
    setState(
      () => _waiting = sure
          ? null
          : Timer(Motion.secondTap, () => setState(() => _waiting = null)),
    );
    if (sure) widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) => DeskButton(
    _waiting == null ? widget.label : 'Click again',
    onTap: widget.onTap == null ? null : _tap,
    tone: _waiting == null ? widget.tone : Tone.bad,
    height: widget.height,
    bare: widget.bare,
  );
}

/// A choice between a few things.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.size = 16,
    this.wide = false,
  });

  final Map<T, String> items;
  final T value;
  final ValueChanged<T> onChanged;
  final double size;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    Widget item(T v, String name) {
      final on = v == value;
      return Press(
        onTap: () => onChanged(v),
        radius: 11,
        selected: on,
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: wide ? 2 : 12),
          decoration: BoxDecoration(
            color: on ? t.main.fill : null,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            widthFactor: wide ? null : 1,
            child: Text(
              name,
              maxLines: 1,
              style: t.style(
                size,
                weight: 600,
                color: on ? t.main.ink : t.tabOff,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.track,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        spacing: 3,
        children: [
          for (final MapEntry(key: v, value: name) in items.entries)
            wide ? Expanded(child: item(v, name)) : item(v, name),
        ],
      ),
    );
  }
}

/// A name above a control.
class Labelled extends StatelessWidget {
  const Labelled(this.label, {super.key, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 7,
      children: [
        Text(label, style: t.style(14, color: t.muted)),
        child,
      ],
    );
  }
}

/// A box to type in. [onDone] comes when Enter is pressed or the box is left.
class Field extends StatefulWidget {
  const Field({
    super.key,
    required this.label,
    required this.value,
    this.onChanged,
    this.onDone,
    this.hint = '',
    this.title = false,
    this.now = false,
  });

  final String label; // for screen readers
  final String value, hint;
  final ValueChanged<String>? onChanged, onDone;
  final bool title; // looks like a heading
  final bool now; // ready to type in as soon as it appears

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field>
    implements TextSelectionGestureDetectorBuilderDelegate {
  late final _text = TextEditingController(text: widget.value);
  late final _focus = FocusNode()..addListener(_focusChanged);
  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);

  @override
  final editableTextKey = GlobalKey<EditableTextState>();
  @override
  bool get forcePressEnabled => false;
  @override
  bool get selectionEnabled => true;

  @override
  void initState() {
    super.initState();
    if (!widget.now) return;
    _focus.requestFocus();
    _text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _text.text.length,
    );
  }

  void _focusChanged() {
    if (!_focus.hasFocus) widget.onDone?.call(_text.text);
    setState(() {});
  }

  @override
  void didUpdateWidget(Field old) {
    super.didUpdateWidget(old);
    // While someone types, only a real change from outside may replace the text.
    if (widget.value != old.value && widget.value != _text.text) {
      _text.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final style = widget.title ? t.style(28, weight: 700) : t.style(16);
    final radius = widget.title ? 10.0 : 12.0;
    return Semantics(
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.text,
        child: Listener(
          onPointerDown: (_) => _focus.requestFocus(),
          child: _gestures.buildGestureDetector(
            behavior: HitTestBehavior.opaque,
            child: CustomPaint(
              foregroundPainter: _focus.hasFocus
                  ? Ring(focusBlue, radius)
                  : null,
              child: Container(
                height: 46,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.title ? 0 : 14,
                ),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: widget.title ? null : t.raised,
                  borderRadius: BorderRadius.circular(radius),
                ),
                child: Stack(
                  children: [
                    ListenableBuilder(
                      listenable: _text,
                      builder: (_, _) => _text.text.isEmpty
                          ? ExcludeSemantics(
                              child: Text(
                                widget.hint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style.copyWith(
                                  color: t.muted.withValues(alpha: .7),
                                ),
                              ),
                            )
                          : const SizedBox(),
                    ),
                    EditableText(
                      key: editableTextKey,
                      controller: _text,
                      focusNode: _focus,
                      style: style,
                      cursorColor: t.text,
                      backgroundCursorColor: t.muted,
                      selectionColor: focusBlue.withValues(alpha: .4),
                      rendererIgnoresPointer: true,
                      onChanged: widget.onChanged,
                      onSubmitted: (_) => _focus.unfocus(),
                      inputFormatters: [LengthLimitingTextInputFormatter(2000)],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Something that opens a list below it. The list closes with Escape or a click beside it.
class Dropdown extends StatefulWidget {
  const Dropdown({super.key, required this.child, required this.list});
  final Widget Function(VoidCallback toggle) child;
  final Widget Function(VoidCallback close) list;

  @override
  State<Dropdown> createState() => _DropdownState();
}

class _DropdownState extends State<Dropdown> {
  final _menu = OverlayPortalController();
  final _link = LayerLink();

  void _close() {
    if (_menu.isShowing) _menu.hide();
  }

  Map<ShortcutActivator, VoidCallback> get _keys => {
    const SingleActivator(LogicalKeyboardKey.escape): _close,
  };

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: _keys,
    child: TapRegion(
      groupId: this,
      onTapOutside: (_) => _close(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _menu,
          overlayChildBuilder: (context) => _list(DeckTheme.of(context)),
          child: widget.child(_menu.toggle),
        ),
      ),
    ),
  );

  Widget _list(DeckTheme t) => Align(
    alignment: Alignment.topLeft,
    child: CompositedTransformFollower(
      link: _link,
      targetAnchor: Alignment.bottomLeft,
      offset: const Offset(0, 6),
      showWhenUnlinked: false,
      child: TapRegion(
        groupId: this,
        child: CallbackShortcuts(
          bindings: _keys,
          child: Container(
            constraints: BoxConstraints(minWidth: _link.leaderSize?.width ?? 0),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: t.raised,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [t.lift],
            ),
            child: widget.list(_close),
          ),
        ),
      ),
    ),
  );
}

/// A box that opens a list to choose from.
class Pick<T> extends StatelessWidget {
  const Pick({
    super.key,
    required this.label,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final Map<T, String> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Dropdown(
      child: (toggle) => Press(
        onTap: toggle,
        radius: 12,
        label: label,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(items[value] ?? 'Choose one', style: t.style(16)),
              ),
              DeckIcon('down', size: 18, color: t.text),
            ],
          ),
        ),
      ),
      list: (close) => SizedBox(
        width: 268,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final MapEntry(key: v, value: name) in items.entries)
              Press(
                onTap: () {
                  close();
                  onChanged(v);
                },
                radius: 10,
                selected: v == value,
                child: Container(
                  height: 40,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: v == value ? t.main.fill : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    name,
                    style: t.style(16, color: v == value ? t.main.ink : t.text),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A title and a detail, with a control on the right.
class Line extends StatelessWidget {
  const Line(this.title, {super.key, this.detail, this.size = 17, this.child});
  final String title;
  final String? detail;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(title, style: t.style(size, weight: 600)),
                if (detail != null)
                  Text(
                    detail!,
                    style: t.style(size - 2, color: t.muted, height: 1.35),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          ?child,
        ],
      ),
    );
  }
}

/// A setting that is on or off.
class SwitchLine extends StatelessWidget {
  const SwitchLine(
    this.title, {
    super.key,
    this.detail,
    required this.on,
    required this.onChanged,
    this.size = 17,
    this.color,
  });

  final String title;
  final String? detail;
  final bool on;
  final ValueChanged<bool> onChanged;
  final double size;
  final Color? color; // when on

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Line(
      title,
      detail: detail,
      size: size,
      child: Press(
        onTap: () => onChanged(!on),
        radius: 16,
        toggled: on,
        label: title,
        child: AnimatedContainer(
          duration: Motion.colour,
          width: 56,
          height: 32,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: on ? color ?? t.toggle.fill : const Color(0xFF7A808C),
            borderRadius: BorderRadius.circular(16),
          ),
          child: AnimatedAlign(
            duration: still ? Duration.zero : Motion.pressUp,
            curve: Motion.spring,
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: t.toggle.ink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The four coloured squares.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();
  static const _squares = [
    (0.0, 0.0, Color(0xFF1677FF)),
    (17.0, 0.0, Color(0xFFFF8A00)),
    (0.0, 17.0, Color(0xFF10B26C)),
    (17.0, 17.0, Color(0xFFF0417C)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 30);
    for (final (x, y, color) in _squares) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 13, 13),
          const Radius.circular(4),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
