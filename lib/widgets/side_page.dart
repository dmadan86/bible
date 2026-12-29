import 'package:material_ui/material_ui.dart';

import 'round_button.dart';
import 'sheet_parts.dart';
import 'stroke_icon.dart';

/// A page that opens over a tab, with a way back at its top.
class SidePage extends StatelessWidget {
  const SidePage({
    required this.onBack,
    required this.children,
    this.title,
    super.key,
  });

  final VoidCallback onBack;
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: EdgeInsets.only(
            bottom: 30 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
              child: Row(
                spacing: 10,
                children: [
                  RoundButton(
                    label: 'Back',
                    shapes: StrokeIcon.back,
                    onTap: onBack,
                  ),
                  if (title case final title?)
                    Expanded(child: SheetTitle(title)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
