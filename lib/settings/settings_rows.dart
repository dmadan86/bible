import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/stroke_icon.dart';

/// Rows that belong together, on one surface.
class SettingsRows extends StatelessWidget {
  const SettingsRows(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.of(context).surface,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              indent: 16,
              endIndent: 16,
              color: AppColors.of(context).hairline,
            ),
          row,
        ],
      ],
    ),
  );
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.title,
    required this.onTap,
    this.shapes,
    this.detail,
    this.value,
    super.key,
  });

  final String title;
  final String? detail;
  final String? shapes;

  /// What it is set to now.
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            spacing: 14,
            children: [
              if (shapes case final shapes?)
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.accentTint,
                    shape: BoxShape.circle,
                  ),
                  child: StrokeIcon(shapes, size: 17, color: colors.accent),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      title,
                      style: AppType.sans(
                        size: 15,
                        height: 1.3,
                        weight: FontWeight.w500,
                        color: colors.text,
                      ),
                    ),
                    if (detail case final detail?)
                      Text(
                        detail,
                        style: AppType.sans(
                          size: 13,
                          height: 1.4,
                          color: colors.textDim,
                        ),
                      ),
                  ],
                ),
              ),
              if (value case final value?)
                // The title has the first claim on the room.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: AppType.sans(size: 13, color: colors.textMuted),
                  ),
                ),
              StrokeIcon(StrokeIcon.forward, size: 16, color: colors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
