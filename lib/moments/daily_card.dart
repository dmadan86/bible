import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/scripture_text.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../theme/cover_colors.dart';
import '../theme/motion.dart';
import '../widgets/stroke_icon.dart';
import 'daily_notes.dart';
import 'daily_notes_sheet.dart';
import 'moment_actions.dart';
import 'moment_text.dart';
import 'moments.dart';
import 'quote.dart';

/// The verse of this morning or evening, at the top of Home.
class DailyCard extends ConsumerWidget {
  const DailyCard({super.key});

  static const morningPicture = 'assets/scenes/genesis.jpg';
  static const eveningPicture = 'assets/scenes/genesis-stars.jpg';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final daily = ref.watch(dailyVerseProvider);
    if (daily == null) return const SizedBox.shrink();
    final moment = ref.watch(momentTextProvider(daily.pick.id)).value;
    if (moment == null) return const SizedBox.shrink();
    final notes = ref.watch(dailyNotesProvider);
    final colors = AppColors.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: FadeIn(
            key: ValueKey(daily.pick.id),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Verse(daily: daily, moment: moment),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 16,
                        children: [
                          if (daily.words case final words?) Quote(words),
                          MomentActions(
                            moment,
                            more: [
                              if (!notes.any)
                                PillButton(
                                  label: 'Every day',
                                  spoken: 'Get a verse every day',
                                  shapes: StrokeIcon.bell,
                                  onTap: () => showDailyNotes(context),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Verse extends StatelessWidget {
  const _Verse({required this.daily, required this.moment});

  final DailyVerse daily;
  final MomentText moment;

  @override
  Widget build(BuildContext context) {
    final white = CoverColors.onPhoto.foreground;
    final text = moment.text;
    final style = AppType.serif(
      size: switch (text.length) {
        < 130 => 25,
        < 230 => 21,
        _ => 18,
      },
      weight: FontWeight.w500,
      height: 1.36,
      color: white,
    );
    final small = AppType.sans(
      size: 13,
      weight: FontWeight.w600,
      height: 1.3,
      color: white,
    );
    return DailyPicture(
      picture: daily.evening
          ? DailyCard.eveningPicture
          : DailyCard.morningPicture,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 290),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: MergeSemantics(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 96,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    [daily.label, ?daily.occasion].join(' · '),
                    style: small,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Text.rich(
                      TextSpan(children: scriptureSpans(text, style)),
                      semanticsLabel: text,
                      style: style,
                    ),
                    Text(moment.place, style: small),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The picture behind the verse, darker where the words are.
class DailyPicture extends StatelessWidget {
  const DailyPicture({required this.picture, this.child, super.key});

  final String picture;
  final Widget? child;

  static const _shade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.2, 0.37, 1],
    colors: [
      Color(0x80000000),
      Color(0x40000000),
      Color(0xA6000000),
      Color(0xB8000000),
    ],
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: CoverColors.onPhoto.background,
      image: DecorationImage(
        image: AssetImage(picture),
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
      ),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: _shade),
      child: child,
    ),
  );
}
