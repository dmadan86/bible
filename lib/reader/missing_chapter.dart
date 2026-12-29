import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_database.dart';
import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/sheet_parts.dart';
import 'reader_controller.dart';

/// Stands in for a chapter that the open translation does not have.
class MissingChapter extends ConsumerWidget {
  const MissingChapter(
    this.place, {
    required this.database,
    required this.padding,
    super.key,
  });

  final Reference place;
  final BibleDatabase database;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearest = database.nearest(place);
    return SingleChildScrollView(
      padding: padding,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 40, 8, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: [
            Text(
              'This translation does not have ${place.title}.',
              textAlign: TextAlign.center,
              style: AppType.serif(
                size: 18,
                height: 1.4,
                color: AppColors.of(context).text,
              ),
            ),
            SheetButton(
              label: 'Go to ${nearest.title}',
              onTap: () => ref.read(readerProvider.notifier).goTo(nearest),
            ),
          ],
        ),
      ),
    );
  }
}
