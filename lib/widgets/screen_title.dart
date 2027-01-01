import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'round_button.dart';
import 'stroke_icon.dart';

/// Title line at the top of a tab.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(
    this.text, {
    this.onBack,
    this.actions = const [],
    super.key,
  });

  final String text;

  /// For a page that opened over a tab.
  final VoidCallback? onBack;

  /// Buttons at the end of the line.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(onBack == null ? 20 : 12, 12, 14, 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          if (onBack case final onBack?) ...[
            RoundButton(label: 'Back', shapes: StrokeIcon.back, onTap: onBack),
            const SizedBox(width: 10),
          ],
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
