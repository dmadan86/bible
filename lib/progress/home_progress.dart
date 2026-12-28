import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../bible/book.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/section_colors.dart';
import 'progress.dart';
import 'progress_ring.dart';

/// Both testaments on Home, with how much of each part has been read.
class HomeProgress extends ConsumerWidget {
  const HomeProgress({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final read = ref.watch(chaptersReadProvider);
    final all = Progress.of(Book.values, read);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    '${all.inChapters} chapters read',
                    style: AppType.sans(size: 14, color: colors.textMuted),
                  ),
                  Text(
                    'Your way through the Bible',
                    style: AppType.sans(
                      size: 20,
                      weight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final old in [true, false]) ...[
            const SizedBox(height: 16),
            _Testament(
              title: old ? 'Old Testament' : 'New Testament',
              progress: Progress.of(
                Book.values.where((book) => book.isOldTestament == old),
                read,
              ),
            ),
            const SizedBox(height: 10),
            _Tiles(
              tiles: [
                for (final section in Section.values)
                  if (section.isOldTestament == old)
                    _SectionTile(
                      section: section,
                      progress: Progress.of(section.books, read),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Testament extends StatelessWidget {
  const _Testament({required this.title, required this.progress});

  final String title;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      header: true,
      label: '$title, ${progress.percent} read',
      excludeSemantics: true,
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              title,
              style: AppType.serif(
                size: 17,
                weight: FontWeight.w500,
                color: colors.text,
              ),
            ),
          ),
          Text(
            progress.percent,
            style: AppType.sans(
              size: 14,
              weight: FontWeight.w600,
              color: colors.textDim,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two side by side on a phone, four on wider screens, and one under the other
/// where large text needs the room.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 10.0;
      final least = 150 * MediaQuery.textScalerOf(context).scale(1);
      final fit = (constraints.maxWidth + gap) ~/ (least + gap);
      final columns = fit >= 4 ? 4 : min(2, max(1, fit));
      return Column(
        spacing: gap,
        children: [
          for (var i = 0; i < tiles.length; i += columns)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (final tile in tiles.skip(i).take(columns))
                    Expanded(child: tile),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.section, required this.progress});

  final Section section;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = sectionColor(section);
    void open() => context.go(AppRoutes.progress(section));
    return Semantics(
      button: true,
      label:
          '${section.title}, ${progress.percent} read, '
          '${progress.inChapters} chapters finished',
      excludeSemantics: true,
      onTap: open,
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(color.withValues(alpha: 0.26), colors.surface),
                Color.alphaBlend(color.withValues(alpha: 0.12), colors.surface),
              ],
            ),
          ),
          child: InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 2,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            section.title,
                            style: AppType.sans(
                              size: 16,
                              weight: FontWeight.w600,
                              color: sectionTextColor(section),
                            ),
                          ),
                        ),
                        Text(
                          progress.inChapters,
                          style: AppType.sans(size: 12, color: colors.textDim),
                        ),
                      ],
                    ),
                  ),
                  ProgressRing(
                    part: progress.part,
                    color: color,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: FittedBox(
                        child: Text(
                          progress.percent,
                          style: AppType.sans(
                            size: 12,
                            weight: FontWeight.w600,
                            color: colors.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
