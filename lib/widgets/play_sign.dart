import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The solid triangle of the designs, or two bars while something plays.
class PlaySign extends StatelessWidget {
  const PlaySign({
    required this.color,
    this.playing = false,
    this.size = 14,
    super.key,
  });

  final Color color;
  final bool playing;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#fff">'
    '<path d="${playing ? 'M6 4h4v16H6zM14 4h4v16h-4z' : 'M7 4l13 8-13 8z'}"/>'
    '</svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
