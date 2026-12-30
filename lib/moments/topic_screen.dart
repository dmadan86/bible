import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/scripture_text.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/side_page.dart';
import 'moment_actions.dart';
import 'moment_text.dart';
import 'moments.dart';
import 'quote.dart';
import 'topic_shelf.dart';

/// Verses for one situation in life, with what a pastor wrote about them.
class TopicScreen extends ConsumerWidget {
  const TopicScreen({required this.id, super.key});

  final String id;

  /// Topics where some who open them may be in danger.
  static const heavy = {'depression', 'sadness', 'grief', 'loneliness'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final moments = ref.watch(momentsProvider).value;
    final index = moments?.topics.indexWhere((topic) => topic.id == id) ?? -1;
    final topic = index < 0 ? null : moments!.topics[index];
    final cloth = topicColors(index < 0 ? 0 : index, colors);
    return SidePage(
      long: true,
      onBack: () => context.go(Destination.home.path),
      children: [
        if (topic != null) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
            decoration: BoxDecoration(
              color: cloth.background,
              borderRadius: BorderRadius.circular(18),
            ),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      topic.title,
                      style: AppType.serif(
                        size: 30,
                        weight: FontWeight.w600,
                        height: 1.15,
                        color: cloth.foreground,
                      ),
                    ),
                  ),
                  Text(
                    topic.line,
                    style: AppType.sans(
                      size: 15,
                      height: 1.4,
                      color: cloth.foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (heavy.contains(topic.id)) const _Help(),
          for (final pick in topic.verses)
            _Entry(pick, moments!.wordsOn(pick), key: ValueKey(pick.id)),
        ],
      ],
    );
  }
}

/// Said plainly, since a verse is no replacement for help.
class _Help extends StatelessWidget {
  const _Help();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        'If you are in danger or think about ending your life, please call '
        'your local emergency number now, or talk to someone you trust.',
        style: AppType.sans(size: 14, height: 1.5, color: colors.text),
      ),
    );
  }
}

class _Entry extends ConsumerWidget {
  const _Entry(this.pick, this.words, {super.key});

  final VersePick pick;
  final PastorWords? words;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final moment = ref.watch(momentTextProvider(pick.id)).value;
    if (moment == null) return const SizedBox(height: 180);
    final style = AppType.serif(
      size: 20,
      weight: FontWeight.w500,
      height: 1.42,
      color: colors.text,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Text.rich(
                  TextSpan(children: scriptureSpans(moment.text, style)),
                  semanticsLabel: moment.text,
                  style: style,
                ),
                Text(
                  moment.place,
                  style: AppType.sans(
                    size: 13,
                    weight: FontWeight.w600,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
          if (words case final words?) Quote(words),
          MomentActions(moment),
        ],
      ),
    );
  }
}
