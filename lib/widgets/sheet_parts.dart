import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';

class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppType.serif(
        size: 22,
        weight: FontWeight.w500,
        color: AppColors.of(context).text,
      ),
    ),
  );
}

/// A full-width button of a sheet. The [primary] one is filled.
class SheetButton extends StatelessWidget {
  const SheetButton({
    required this.label,
    required this.onTap,
    this.primary = false,
    this.spoken,
    super.key,
  });

  final String label;

  /// What screen readers say, where [label] is not enough on its own.
  final String? spoken;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      child: Material(
        color: primary ? colors.accent : colors.surface,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            alignment: Alignment.center,
            child: Text(
              label,
              semanticsLabel: spoken,
              textAlign: TextAlign.center,
              style: AppType.sans(
                size: 14,
                weight: FontWeight.w600,
                color: primary ? colors.onAccent : colors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
