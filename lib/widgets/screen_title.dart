import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';

/// Title line at the top of a tab.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {this.actions = const [], super.key});

  final String text;

  /// Buttons at the end of the line.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 14, 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: AppType.serif(
                  size: 26,
                  weight: FontWeight.w500,
                  color: AppColors.of(context).text,
                ),
              ),
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );
}
