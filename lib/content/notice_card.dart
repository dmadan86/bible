import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/stroke_icon.dart';
import 'content_providers.dart';

/// A few words from Bible Waves at the top of Home.
class NoticeCard extends ConsumerWidget {
  const NoticeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(noticeProvider);
    if (notice == null) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        padding: const EdgeInsets.fromLTRB(18, 6, 6, 18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Text(
                        notice.title,
                        style: AppType.serif(
                          size: 19,
                          weight: FontWeight.w600,
                          height: 1.25,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        notice.text,
                        style: AppType.sans(
                          size: 14,
                          height: 1.45,
                          color: colors.textDim,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Semantics(
              container: true,
              button: true,
              label: 'Close this notice',
              excludeSemantics: true,
              onTap: ref.read(noticeProvider.notifier).close,
              child: InkResponse(
                onTap: ref.read(noticeProvider.notifier).close,
                radius: 22,
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: StrokeIcon(StrokeIcon.close, color: colors.textDim),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
