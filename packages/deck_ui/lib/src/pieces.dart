import 'package:flutter/widgets.dart';

import 'deck_icon.dart';
import 'deck_key.dart';
import 'motion.dart';
import 'theme.dart';

/// Shrinks a little under the finger and springs back.
class Springy extends StatefulWidget {
  const Springy({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = Motion.buttonPress,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final String? label; // for screen readers, when the child has no text

  @override
  State<Springy> createState() => _SpringyState();
}

class _SpringyState extends State<Springy> {
  bool _down = false;
  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onTap != null,
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale:
            _down &&
                widget.onTap != null &&
                !MediaQuery.disableAnimationsOf(context)
            ? widget.scale
            : 1,
        duration: _down ? Motion.pressDown : Motion.pressUp,
        curve: _down ? Curves.easeOut : Motion.spring,
        child: widget.child,
      ),
    ),
  );
}

/// A rounded surface.
class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(18),
    this.height,
  });

  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Container(
      padding: padding,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color ?? t.surface,
        borderRadius: BorderRadius.circular(t.radius),
      ),
      child: child,
    );
  }
}

/// The wide button at the bottom of a screen.
class WideButton extends StatelessWidget {
  const WideButton(
    this.label, {
    super.key,
    required this.onPress,
    this.main = true,
  });

  final String label;
  final VoidCallback? onPress;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Springy(
      onTap: onPress,
      scale: Motion.widePress,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        width: double.infinity,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: main ? t.main.fill : t.surface,
          borderRadius: BorderRadius.circular(t.radius),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: t.style(17, weight: 600, color: main ? t.main.ink : t.text),
        ),
      ),
    );
  }
}

/// A round button with an icon.
class RoundButton extends StatelessWidget {
  const RoundButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onPress,
    this.size = 48,
  });

  final String icon;
  final String label;
  final VoidCallback onPress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Springy(
      onTap: onPress,
      label: label,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: t.surface, shape: BoxShape.circle),
        child: DeckIcon(icon, color: t.text),
      ),
    );
  }
}

/// A back button and the name of the screen.
class TitleRow extends StatelessWidget {
  const TitleRow(this.title, {super.key, this.onBack});
  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (onBack != null) ...[
        RoundButton('back', label: 'Back', onPress: onBack!),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DeckTheme.of(context).style(26, weight: 700, height: 1.1),
          ),
        ),
      ),
    ],
  );
}

/// A small coloured square with an icon. It glows in Lit keys.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    required this.paint,
    required this.size,
    required this.radius,
    required this.iconSize,
    this.glows = true,
  });

  final String icon;
  final Paint2 paint;
  final double size, radius, iconSize;
  final bool glows;

  @override
  Widget build(BuildContext context) {
    final lit = DeckTheme.of(context).lit;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: paint.fill,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          if (lit && glows)
            BoxShadow(
              color: paint.fill.withValues(alpha: .4),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: CustomPaint(
        painter: lit ? Bevel(radius: radius) : null,
        child: Center(
          child: DeckIcon(icon, size: iconSize, color: paint.ink),
        ),
      ),
    );
  }
}

/// A numbered instruction.
class StepCard extends StatelessWidget {
  const StepCard(
    this.number,
    this.title,
    this.text, {
    super.key,
    this.done = false,
    this.next = false,
  });

  final int number;
  final String title;
  final String text;
  final bool done;
  final bool next; // the one to do now

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final paint = done
        ? t.done
        : next
        ? t.main
        : Paint2(t.raised, t.text);
    return Tile(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: paint.fill,
              shape: BoxShape.circle,
            ),
            child: done
                ? DeckIcon('tick', size: 22, color: paint.ink, stroke: 3)
                : MediaQuery.withNoTextScaling(
                    child: Text(
                      '$number',
                      style: t.style(18, weight: 700, color: paint.ink),
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  semanticsLabel: done ? '$title, done' : null,
                  style: t.style(18, weight: 600),
                ),
                const SizedBox(height: 4),
                Text(text, style: t.style(15, color: t.muted, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A short status with an icon.
class StatusRow extends StatelessWidget {
  const StatusRow(
    this.text, {
    super.key,
    this.icon = 'usb',
    required this.paint,
  });

  final String text;
  final String icon;
  final Paint2 paint;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Tile(
      color: paint.fill,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          DeckIcon(icon, size: 26, color: paint.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: DeckTheme.of(context)
                  .style(16, weight: 600, color: paint.ink),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A line of text that rises in when it changes.
class StatusLine extends StatelessWidget {
  const StatusLine(this.text, {super.key, required this.style, this.lines = 1});
  final String text;
  final TextStyle style;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: true,
      child: TweenAnimationBuilder(
        key: ValueKey(text),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: Motion.line,
        curve: Curves.easeOut,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, still ? 0 : Motion.lineRise * (1 - v)),
            child: child,
          ),
        ),
        child: Text(
          text,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }
}

/// A row that opens another screen.
class LinkRow extends StatelessWidget {
  const LinkRow({
    super.key,
    required this.icon,
    required this.paint,
    required this.title,
    required this.value,
    required this.onPress,
  });

  final String icon;
  final Paint2 paint;
  final String title;
  final String value;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Springy(
      onTap: onPress,
      scale: Motion.widePress,
      child: Tile(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            IconTile(icon, paint: paint, size: 48, radius: 14, iconSize: 26),
            const SizedBox(width: 14),
            Text(title, style: t.style(18, weight: 600)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: t.style(16, color: t.muted),
              ),
            ),
            const SizedBox(width: 14),
            DeckIcon('forward', size: 20, color: t.text),
          ],
        ),
      ),
    );
  }
}

/// A setting that is on or off.
class SwitchRow extends StatelessWidget {
  const SwitchRow(
    this.title, {
    super.key,
    this.detail,
    required this.on,
    required this.onChanged,
  });

  final String title;
  final String? detail;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return MergeSemantics(
      child: Semantics(
        toggled: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!on),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: t.style(17, weight: 600)),
                      if (detail != null) ...[
                        const SizedBox(height: 2),
                        Text(detail!, style: t.style(14, color: t.muted)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: Motion.colour,
                  width: 56,
                  height: 32,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: on ? t.toggle.fill : const Color(0xFF7A808C),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: AnimatedAlign(
                    duration: still ? Duration.zero : Motion.pressUp,
                    curve: Motion.spring,
                    alignment: on
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A big picture at the top of a screen.
class Picture extends StatelessWidget {
  const Picture(this.icon, {super.key, required this.paint});
  final String icon;
  final Paint2 paint;

  @override
  Widget build(BuildContext context) => Tile(
    color: paint.fill,
    height: MediaQuery.sizeOf(context).height < 600 ? 120 : 250,
    padding: const EdgeInsets.all(12),
    child: Center(
      child: FittedBox(
        child: DeckIcon(icon, size: 136, color: paint.ink, stroke: 1.5),
      ),
    ),
  );
}
