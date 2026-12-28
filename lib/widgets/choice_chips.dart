import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';

/// A small set of options of which one is chosen.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.semanticLabel,
    super.key,
  });

  final List<T> values;
  final T? selected;
  final String Function(T value) label;
  final String Function(T value)? semanticLabel;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          Semantics(
            button: true,
            inMutuallyExclusiveGroup: true,
            selected: value == selected,
            label: (semanticLabel ?? label)(value),
            excludeSemantics: true,
            onTap: () => onSelected(value),
            child: Material(
              color: value == selected ? colors.accent : colors.surface,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => onSelected(value),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      label(value),
                      style: AppType.sans(
                        size: 14,
                        weight: FontWeight.w500,
                        color: value == selected
                            ? colors.onAccent
                            : colors.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
