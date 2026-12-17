import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'deck_icon.dart';
import 'lit.dart';

enum KeyState { idle, running, ok, failed, confirm }

/// One lit key. Motion is only the press for now; the rest comes with the themes phase.
class DeckKey extends StatefulWidget {
  const DeckKey({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onPress,
    this.state = KeyState.idle,
  });

  final String label;
  final String icon;
  final String color;
  final KeyState state;
  final VoidCallback onPress;

  @override
  State<DeckKey> createState() => _DeckKeyState();
}

class _DeckKeyState extends State<DeckKey> {
  bool _down = false;

  void _set(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final alert =
        widget.state == KeyState.failed || widget.state == KeyState.confirm;
    final c = alert ? Lit.failed : Lit.color(widget.color);
    final label = widget.state == KeyState.confirm ? 'Tap again' : widget.label;
    final icon = switch (widget.state) {
      KeyState.ok => 'tick',
      KeyState.failed => 'cross',
      _ => widget.icon,
    };
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: widget.onPress,
      child: GestureDetector(
        onTapDown: (_) {
          _set(true);
          HapticFeedback.lightImpact();
        },
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onPress,
        child: AnimatedScale(
          scale: _down && !still ? .93 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: Duration(milliseconds: still ? 0 : 120),
            decoration: BoxDecoration(
              color: c.fill,
              borderRadius: BorderRadius.circular(Lit.radius),
              boxShadow: [
                if (c.glows)
                  BoxShadow(
                    color: c.fill.withValues(alpha: _down ? .75 : .45),
                    blurRadius: _down ? 30 : 22,
                    offset: const Offset(0, 6),
                  ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Lit.radius),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, .02, .97, 1],
                colors: [
                  Color(0x47FFFFFF),
                  Color(0x00FFFFFF),
                  Color(0x00000000),
                  Color(0x2E000000),
                ],
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Opacity(
              opacity: widget.state == KeyState.running ? .55 : 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      child: DeckIcon(icon, size: 44, color: c.ink),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Lit.style(15, weight: 600, color: c.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
