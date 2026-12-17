import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Outline icons on a 24 x 24 grid. Paths come from design/source, except `note`, `square` and `cross`.
const _paths = {
  'code': 'M8 6l-6 6 6 6M16 6l6 6-6 6M14 4l-4 16',
  'terminal': 'M5 4h14a3 3 0 0 1 3 3v10a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3zM7 9l3 3-3 3M13 15h4',
  'globe': 'M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18M3 12h18M12 3c4 4 4 14 0 18M12 3c-4 4-4 14 0 18',
  'note': 'M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 8h6M9 12h6M9 16h3',
  'square':
      'M7 4h10a3 3 0 0 1 3 3v10a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3z',
  'tick': 'M5 12.5l4.5 4.5L19 7.5',
  'cross': 'M6 6l12 12M18 6L6 18',
  'usb': 'M12 21V4M9 7l3-3 3 3M12 17l-5-3v-3M12 14l5-3V8M6 8h2v3H6zM16 5h2v3h-2zM10.5 21h3',
  'computer': 'M4 4h16v11H4zM9 20h6M12 15v5',
  'offline': 'M3 3l18 18M4 4h12a4 4 0 0 1 4 4v7M4 8v7h9M9 20h6',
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
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" '
    'stroke-linecap="round" stroke-linejoin="round">'
    '<path d="${_paths[name] ?? _paths['square']}"/></svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}
