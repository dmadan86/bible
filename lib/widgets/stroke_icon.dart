import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A line icon from the designs, given as the shapes inside its `<svg>`.
class StrokeIcon extends StatelessWidget {
  const StrokeIcon(
    this.shapes, {
    required this.color,
    this.size = 18,
    super.key,
  });

  static const person =
      '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0116 0"/>';
  static const shield =
      '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/>';
  static const back = '<path d="M15 5l-7 7 7 7"/>';
  static const forward = '<path d="M9 5l7 7-7 7"/>';
  static const close = '<path d="M6 6l12 12M18 6L6 18"/>';
  static const copy =
      '<rect x="8" y="8" width="12" height="12" rx="2"/>'
      '<path d="M16 8V5a1 1 0 00-1-1H5a1 1 0 00-1 1v10a1 1 0 001 1h3"/>';
  static const down = '<path d="M5 9l7 7 7-7"/>';
  static const up = '<path d="M5 15l7-7 7 7"/>';
  static const more = '<path d="M12 5v.01M12 12v.01M12 19v.01"/>';
  static const device =
      '<rect x="6" y="2.5" width="12" height="19" rx="2"/><path d="M6 17h12"/>';
  static const search =
      '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>';
  static const bell =
      '<path d="M6 16v-5a6 6 0 0112 0v5l2 2H4z"/><path d="M10 21h4"/>';
  static const pencil =
      '<path d="M4 20h4l10-10-4-4L4 16z"/><path d="M13 7l4 4"/>';
  static const note = '<path d="M5 4h14v12H9l-4 4z"/>';
  static const columns =
      '<rect x="3" y="4" width="8" height="16" rx="1.5"/>'
      '<rect x="13" y="4" width="8" height="16" rx="1.5"/>';
  static const bookmark = '<path d="M6 4h12v16l-6-4-6 4z"/>';
  static const calendar =
      '<rect x="4" y="5" width="16" height="15" rx="2"/>'
      '<path d="M4 10h16M8 3v4M16 3v4"/>';
  static const sort = '<path d="M8 5v14M4 15l4 4 4-4M14 6h7M14 12h5M14 18h3"/>';
  static const backup = '<path d="M12 4v11M8 11l4 4 4-4M5 16v4h14v-4"/>';
  static const share = '<path d="M12 15V4M8 8l4-4 4 4M5 12v7h14v-7"/>';
  static const listen =
      '<path d="M4 15v-2a8 8 0 0116 0v2M4 14h3v6H6a2 2 0 01-2-2zM20 14h-3v6h1a2 2 0 002-2z"/>';
  static const previous = '<path d="M18 5v14l-10-7zM6 5v14"/>';
  static const next = '<path d="M6 5v14l10-7zM18 5v14"/>';
  static const moon =
      '<path d="M20 14.5A8.5 8.5 0 119.5 4a7 7 0 0010.5 10.5z"/>';
  static const book =
      '<path d="M12 6c-2-2-5-2-9-2v14c4 0 7 0 9 2 2-2 5-2 9-2V4c-4 0-7 0-9 2zM12 6v14"/>';
  static const globe =
      '<circle cx="12" cy="12" r="9"/>'
      '<path d="M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18"/>';
  static const verse = '<path d="M4 6h10M4 12h16M4 18h10"/>';
  static const voice = '<path d="M4 10v4M8 7v10M12 4v16M16 7v10M20 10v4"/>';
  static const check = '<path d="M5 13l4 4L19 7"/>';

  final String shapes;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
    'fill="none" stroke="#fff" stroke-width="2" '
    'stroke-linecap="round" stroke-linejoin="round">$shapes</svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
