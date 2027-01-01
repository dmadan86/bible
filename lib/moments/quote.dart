import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'moments.dart';

/// The words of a pastor on a verse, with who wrote them and where.
class Quote extends StatelessWidget {
  const Quote(this.words, {super.key});

  final PastorWords words;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: colors.accent, width: 2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              words.text,
              style: AppType.serif(
                size: 15,
                height: 1.5,
                color: colors.textDim,
              ),
            ),
            Text(
              '${PastorWords.author}, ${words.book}',
              style: AppType.sans(
                size: 12.5,
                height: 1.35,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
