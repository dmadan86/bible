import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';

/// A short message at the bottom of the screen. Take it from the context before
/// waiting for anything, since the widget may be gone afterwards.
void Function(String text) appMessenger(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  final colors = AppColors.of(context);
  return (text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(text, style: AppType.sans(size: 14, color: colors.text)),
      ),
    );
}
