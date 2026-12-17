import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// Outline icons on a 24 x 24 grid. Paths come from design/source, except `note`, `square`, `cross`,
/// the three for volume and the four for gaming.
const _paths = {
  'code': 'M8 6l-6 6 6 6M16 6l6 6-6 6M14 4l-4 16',
  'terminal': 'M5 4h14a3 3 0 0 1 3 3v10a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3zM7 9l3 3-3 3M13 15h4',
  'globe': 'M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18M3 12h18M12 3c4 4 4 14 0 18M12 3c-4 4-4 14 0 18',
  'note': 'M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 8h6M9 12h6M9 16h3',
  'square':
      'M7 4h10a3 3 0 0 1 3 3v10a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3z',
  'git': 'M6 9v12M6 3a3 3 0 1 0 0 6a3 3 0 0 0 0-6M18 15a3 3 0 1 0 0 6a3 3 0 0 0 0-6M18 15V9a3 3 0 0 0-3-3h-3',
  'screenshot': 'M3 8V6a3 3 0 0 1 3-3h2M16 3h2a3 3 0 0 1 3 3v2M21 16v2a3 3 0 0 1-3 3h-2M8 21H6a3 3 0 0 1-3-3v-2M12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6',
  'restart': 'M20 12a8 8 0 1 1-2.5-5.8M20 2v5h-5',
  'lock': 'M7 11h10a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-6a2 2 0 0 1 2-2zM8 11V8a4 4 0 0 1 8 0v3',
  'previous': 'M19 5L9 12l10 7zM5 5v14',
  'next': 'M5 5l10 7-10 7zM19 5v14',
  'play': 'M7 4l13 8-13 8z',
  'record':
      'M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18M12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6',
  'scene': 'M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z',
  'camera': 'M5 6h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2zM15 11l6-4v10l-6-4',
  'share': 'M5 4h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zM8 21h8M12 14V8M9 11l3-3 3 3',
  'chat': 'M6 4h12a3 3 0 0 1 3 3v7a3 3 0 0 1-3 3h-7l-5 4v-4a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3z',
  'hand': 'M12 20V5M5 12l7-7 7 7',
  'exit': 'M14 4h5v16h-5M10 8l-4 4 4 4M6 12h9',
  'mic': 'M9 6a3 3 0 0 1 6 0v5a3 3 0 0 1-6 0zM5 11a7 7 0 0 0 14 0M12 18v3',
  'volumeup':
      'M3 9v6h4l5 4V5L7 9zM15.5 9.5a4 4 0 0 1 0 5M18.5 6.5a8 8 0 0 1 0 11',
  'volumedown': 'M3 9v6h4l5 4V5L7 9zM15.5 9.5a4 4 0 0 1 0 5',
  'mute': 'M3 9v6h4l5 4V5L7 9zM16 9.5l5 5M21 9.5l-5 5',
  'back': 'M15 5l-7 7 7 7',
  'forward': 'M9 5l7 7-7 7',
  'settings': 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 0 0 0-5M9 14.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 0 0 0-5',
  'gamepad': 'M7 7h10a5 5 0 0 1 5 5v2.5a3 3 0 0 1-5.4 1.8L15.5 15h-7l-1.1 1.3A3 3 0 0 1 2 14.5V12a5 5 0 0 1 5-5zM7.5 9.5v3M6 11h3M15.5 11h.01M18 12.5h.01',
  'clip': 'M4 12a8 8 0 1 0 2.5-5.8M4 2v5h5M12 8v4l3 2',
  'bag': 'M5 8h14l1 11a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2zM8.5 11V7a3.5 3.5 0 0 1 7 0v4',
  'chart': 'M4 4v14a2 2 0 0 0 2 2h14M8 15l3.5-4 3 2.5L20 7',
  'star': 'M12 3l2.7 5.8 6.3.8-4.6 4.3 1.2 6.2L12 17l-5.6 3.1 1.2-6.2L3 9.6l6.3-.8z',
  'tick': 'M5 12.5l4.5 4.5L19 7.5',
  'cross': 'M6 6l12 12M18 6L6 18',
  'usb': 'M12 21V4M9 7l3-3 3 3M12 17l-5-3v-3M12 14l5-3V8M6 8h2v3H6zM16 5h2v3h-2zM10.5 21h3',
  'computer': 'M4 4h16v11H4zM9 20h6M12 15v5',
  'window': 'M5 5h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM3 9h18',
  'box': 'M12 3l8 4.5v9L12 21l-8-4.5v-9zM4 7.5l8 4.5 8-4.5M12 12v9',
  'phone': 'M7 3h10v18H7zM11 18h2',
  'lines': 'M5 6h14M5 12h14M5 18h9',
  'plus': 'M12 5v14M5 12h14',
  'pencil': 'M4 20l1-4L16 5l3 3L8 19zM14 7l3 3',
  'stop': 'M6 6h12v12H6z',
  'expand': 'M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7',
  'timer': 'M12 6a7.5 7.5 0 1 0 0 15a7.5 7.5 0 0 0 0-15M12 10v4l2.5 1.5M9 2h6',
  'search': 'M10.5 4a6.5 6.5 0 1 0 0 13a6.5 6.5 0 0 0 0-13M15.5 15.5L21 21',
  'shield': 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z',
  'power': 'M12 3v9M6.5 7a8 8 0 1 0 11 0',
  'up': 'M12 20V5M6 11l6-6 6 6',
  'down': 'M6 9l6 6 6-6',
  'offline': 'M3 3l18 18M4 4h12a4 4 0 0 1 4 4v7M4 8v7h9M9 20h6',
};

/// The icons to choose from for a button.
const buttonIcons = [
  ...['code', 'terminal', 'globe', 'git', 'screenshot', 'restart'],
  ...['window', 'box', 'play', 'stop', 'previous', 'next'],
  ...['volumeup', 'volumedown', 'mute', 'mic', 'camera', 'share'],
  ...['chat', 'hand', 'exit', 'lock', 'power', 'computer'],
  ...['gamepad', 'record', 'scene', 'clip', 'timer', 'bag'],
  ...['search', 'star', 'chart', 'note', 'lines', 'expand'],
];

/// How strongly some icons are filled, as in the design.
const _fills = {
  'terminal': .25,
  'globe': .18,
  'lock': .25,
  'previous': .3,
  'next': .3,
  'play': .3,
  'record': .25,
  'scene': .25,
  'camera': .25,
  'share': .18,
  'chat': .25,
  'gamepad': .25,
  'bag': .25,
};

class DeckIcon extends StatelessWidget {
  const DeckIcon(
    this.name, {
    super.key,
    this.size = 24,
    required this.color,
    this.stroke = 2.2,
  });

  final String name;
  final double size;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _IconPainter(name, color, stroke),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.name, this.color, this.stroke);
  final String name;
  final Color color;
  final double stroke;

  static final _ready = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    final known = _paths.containsKey(name) ? name : 'square';
    final path = _ready[known] ??= _read(_paths[known]!);
    canvas.scale(size.width / 24);
    final fill = _fills[known];
    if (fill != null) {
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: fill * color.a),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  static Path _read(String data) {
    final p = _PathWriter();
    writeSvgPathDataToPath(data, p);
    return p.path;
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.name != name || old.color != color || old.stroke != stroke;
}

class _PathWriter extends PathProxy {
  final path = Path();

  @override
  void close() => path.close();
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
}
