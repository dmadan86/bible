import 'package:material_ui/material_ui.dart';

import '../widgets/screen_title.dart';

/// Title-only screen, replaced tab by tab in later milestones.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Align(alignment: Alignment.topLeft, child: ScreenTitle(title)),
  );
}
