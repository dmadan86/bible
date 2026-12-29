import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'stroke_icon.dart';

/// A 44 px circle with an icon, in a 48 px area that takes the tap.
class RoundButton extends StatelessWidget {
  const RoundButton({
    required this.label,
    required this.shapes,
    required this.onTap,
    super.key,
  });

  final String label;
  final String shapes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surface,
                shape: BoxShape.circle,
              ),
              child: StrokeIcon(shapes, color: colors.text),
            ),
          ),
        ),
      ),
    );
  }
}
