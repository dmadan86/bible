import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_controller.dart';
import '../reader/share_sheet.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/stroke_icon.dart';
import 'moment_text.dart';

/// What can be done with a verse that is shown outside of its chapter.
class MomentActions extends ConsumerWidget {
  const MomentActions(this.moment, {this.more = const [], super.key});

  final MomentText moment;
  final List<Widget> more;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = moment.passage.title;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        PillButton(
          label: 'Read',
          spoken: 'Read $title in its chapter',
          shapes: StrokeIcon.book,
          onTap: () {
            ref.read(readerProvider.notifier).goTo(moment.passage.first);
            context.go(Destination.read.path);
          },
        ),
        PillButton(
          label: 'Share',
          spoken: 'Share $title',
          shapes: StrokeIcon.share,
          onTap: () => showShare(
            context,
            passage: moment.passage,
            translation: moment.translation,
          ),
        ),
        ...more,
      ],
    );
  }
}

/// A small rounded button with a sign and a word.
class PillButton extends StatelessWidget {
  const PillButton({
    required this.label,
    required this.shapes,
    required this.onTap,
    this.spoken,
    super.key,
  });

  final String label;
  final String? spoken;
  final String shapes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: spoken ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  StrokeIcon(shapes, size: 18, color: colors.accent),
                  Flexible(
                    child: Text(
                      label,
                      style: AppType.sans(
                        size: 14,
                        weight: FontWeight.w600,
                        color: colors.text,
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
