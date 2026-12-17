import 'package:flutter/animation.dart';
import 'package:flutter/services.dart';

Duration _ms(int n) => Duration(milliseconds: n);

/// Every speed, size and curve that moves, in one place, so the feel is easy to tune.
/// Values come from design/source/motion.js.
abstract final class Motion {
  /// Overshoots a little, then settles.
  static const spring = Cubic(.3, 1.45, .5, 1);

  // Press
  static const litPress = Offset(.93, .93);
  static const blocksPress = Offset(1.05, .9); // squash
  static final pressDown = _ms(90);
  static final pressUp = _ms(340);
  static const buttonPress = .93; // round buttons
  static const widePress = .97; // full-width buttons and rows
  /// Pixels a finger may move before it is not a press.
  static const slipCancels = 9.0;

  // What a key shows
  static final colour = _ms(200);
  static final orbit = _ms(900); // one lap of the arc while running
  static const orbitLength = .24;
  static final pop = _ms(360);
  static const popFrom = .3;
  static const popTurn = -25.0; // degrees
  static final shake = _ms(420);
  static const shakeSteps = [-7.0, 6.0, -4.0, 2.0];
  static final worked = _ms(950);
  static final failed = _ms(2600);
  static final secondTap = _ms(4000); // the computer enforces the same time

  // Hold to lift and move
  static final hold = _ms(320);
  static const liftScale = 1.1;
  static const asideScale = .95;
  static const asideOpacity = .82;
  static const tiltPerPixel = 1.1;
  static const tiltMost = 9.0; // degrees
  static final tilt = _ms(220);

  /// How soon the tilt goes back when the finger rests.
  static final level = _ms(70);
  static final drop = _ms(420);

  // Pages
  static const swipeChanges = 55.0; // pixels
  static const rubberBand = .3;
  static const pageGap = 40.0;
  static final slide = _ms(450);
  static final highlight = _ms(400);

  // Connecting
  static const waitOpacity = .35;
  static const waitScale = .95;
  static final arrive = _ms(500);
  static final arriveNext = _ms(55);
  static const arriveScale = .8;
  static const arriveOpacity = .2;

  // Live tiles
  static final glide = _ms(600); // numbers
  static final grab = _ms(300);
  static const litGrab = Size(1.02, 1.12);
  static const blocksGrab = Size(1.1, 1.02); // upright
  static final slash = _ms(300);
  static final box = _ms(500);
  static final boxNext = _ms(70);
  static final boxColour = _ms(300);
  static const boxDown = .18;
  static final spin = _ms(4000); // one turn of the record
  static final bars = _ms(6300); // the sound bars repeat after this

  // Text and theme
  static final line = _ms(280);
  static const lineRise = 6.0;
  static final fade = _ms(250);
}

/// Short vibrations. Android's own touch feedback setting still applies.
abstract final class Buzz {
  static bool on = true;

  static void press() => _do(HapticFeedback.lightImpact);
  static void failed() => _do(HapticFeedback.heavyImpact);
  static void lift() => _do(HapticFeedback.mediumImpact);
  static void move() => _do(HapticFeedback.selectionClick);
  static void drop() => _do(HapticFeedback.lightImpact);

  static void _do(Future<void> Function() f) {
    if (on) f();
  }
}
