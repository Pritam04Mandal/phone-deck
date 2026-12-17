import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'theme.dart';

/// Fades from the old theme to the new one. A picture of the old look is laid on top and fades out, so
/// fonts and shapes change smoothly too, and nothing below loses its place.
class ThemeFade extends StatefulWidget {
  const ThemeFade({super.key, required this.theme, required this.child});
  final DeckTheme theme;
  final Widget child;

  @override
  State<ThemeFade> createState() => _ThemeFadeState();
}

class _ThemeFadeState extends State<ThemeFade>
    with SingleTickerProviderStateMixin {
  final _screen = GlobalKey();
  late final _fade =
      AnimationController(vsync: this, duration: Motion.fade, value: 1)
        ..addStatusListener((s) {
          if (s.isCompleted) setState(_forget);
        });
  ui.Image? _old;

  void _forget() {
    _old?.dispose();
    _old = null;
  }

  @override
  void didUpdateWidget(ThemeFade old) {
    super.didUpdateWidget(old);
    if (old.theme == widget.theme) return;
    _forget();
    try {
      final box =
          _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      _old = box.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
      _fade.forward(from: 0);
    } catch (_) {
      // Nothing has been drawn yet, so there is nothing to fade from.
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _forget();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    textDirection: TextDirection.ltr,
    children: [
      RepaintBoundary(
        key: _screen,
        child: DeckThemeScope(theme: widget.theme, child: widget.child),
      ),
      if (_old case final image?)
        IgnorePointer(
          child: FadeTransition(
            opacity: ReverseAnimation(_fade),
            child: RawImage(image: image, fit: BoxFit.fill),
          ),
        ),
    ],
  );
}
