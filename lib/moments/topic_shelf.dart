import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../bible/book.dart';
import '../home/cover_card.dart';
import '../home/shelf.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/cover_colors.dart';
import 'moments.dart';

/// The cloth of a topic. Neighbours never have the same one.
CoverColors topicColors(int index, AppColors colors) {
  const cloths = [
    Section.letter,
    Section.prophet,
    Section.revelation,
    Section.gospel,
    Section.poetry,
    Section.history,
    Section.acts,
  ];
  return CoverColors.of(cloths[index % cloths.length], colors);
}

/// Situations in life on Home, two above each other.
class TopicShelf extends ConsumerWidget {
  const TopicShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(momentsProvider).value?.topics ?? const [];
    if (topics.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const ShelfTitle(
          title: 'Verses for what you are going through',
          eyebrow: 'Whatever today is like',
        ),
        SidewaysRow(
          children: [
            for (var i = 0; i < topics.length; i += 2)
              Column(
                spacing: 12,
                children: [
                  for (var j = i; j < i + 2 && j < topics.length; j++)
                    _Tile(topics[j], j),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.topic, this.index);

  final Topic topic;
  final int index;

  @override
  Widget build(BuildContext context) {
    final cloth = topicColors(index, AppColors.of(context));
    // All are as high as a title and two lines about it need.
    final height = MediaQuery.textScalerOf(context).scale(76) + 34;
    void open() => context.go(AppRoutes.topic(topic.id));
    return Semantics(
      button: true,
      label: '${topic.title}. ${topic.line}',
      excludeSemantics: true,
      onTap: open,
      child: Material(
        color: cloth.background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 172 * CoverCard.scaleOf(context),
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Flexible(
                    child: Text(
                      topic.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.serif(
                        size: 18,
                        weight: FontWeight.w600,
                        height: 1.15,
                        color: cloth.foreground,
                      ),
                    ),
                  ),
                  Text(
                    topic.line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(
                      size: 12,
                      height: 1.25,
                      color: cloth.foreground,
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
