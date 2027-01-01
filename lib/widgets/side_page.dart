import 'package:material_ui/material_ui.dart';

import 'round_button.dart';
import 'sheet_parts.dart';
import 'stroke_icon.dart';

/// A page that opens over a tab, with a way back that stays at its top.
class SidePage extends StatelessWidget {
  const SidePage({
    required this.onBack,
    required this.children,
    this.title,
    this.long = false,
    super.key,
  });

  static const _width = BoxConstraints(maxWidth: 560);

  final VoidCallback onBack;
  final String? title;
  final List<Widget> children;

  /// Whether to build and draw only what is on the screen, for pages with much
  /// on them.
  final bool long;

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.fromLTRB(
      20,
      0,
      20,
      30 + MediaQuery.paddingOf(context).bottom,
    );
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            constraints: _width,
            padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
            child: Row(
              spacing: 10,
              children: [
                RoundButton(
                  label: 'Back',
                  shapes: StrokeIcon.back,
                  onTap: onBack,
                ),
                if (title case final title?) Expanded(child: SheetTitle(title)),
              ],
            ),
          ),
          // As wide as the screen, so that it can be scrolled from anywhere.
          Expanded(
            child: long
                ? ListView.builder(
                    padding: padding,
                    itemCount: children.length,
                    itemBuilder: (context, index) => _column([children[index]]),
                  )
                : SingleChildScrollView(
                    padding: padding,
                    child: _column(children),
                  ),
          ),
        ],
      ),
    );
  }

  static Widget _column(List<Widget> children) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: _width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}
