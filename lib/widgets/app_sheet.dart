import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Bottom sheet in the app's own colours. A [tall] sheet fills most of the
/// screen; others are as high as their content.
Future<void> showAppSheet(
  BuildContext context, {
  required WidgetBuilder builder,
  bool tall = false,
}) {
  final colors = AppColors.of(context);
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: colors.surface2,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
    ),
    builder: (context) => tall
        ? FractionallySizedBox(heightFactor: 0.9, child: builder(context))
        : Padding(
            // Stays above the keyboard.
            padding: MediaQuery.viewInsetsOf(context),
            child: SingleChildScrollView(
              child: SafeArea(child: builder(context)),
            ),
          ),
  );
}
