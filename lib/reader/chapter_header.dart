import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../settings/reading_settings_sheet.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/play_sign.dart';
import '../widgets/stroke_icon.dart';
import 'book_picker.dart';

/// The chapter that is open, with the ways to change it and its looks.
class ChapterHeader extends ConsumerWidget {
  const ChapterHeader({
    required this.place,
    required this.onPlay,
    this.onChoose,
    this.onVoices,
    super.key,
  });

  final Reference place;

  /// Reads the chapter aloud. Null leaves the button out.
  final VoidCallback? onPlay;

  /// Runs before the reader picks another chapter.
  final VoidCallback? onChoose;

  /// Opens the list of voices. Null leaves the button out.
  final VoidCallback? onVoices;

  static const _titleSize = 22.0;

  /// The text underneath has to know this before the header is laid out.
  static double heightOf(BuildContext context) =>
      12 +
      math.max(
        48,
        MediaQuery.textScalerOf(context).scale(_titleSize) * 1.4 + 4,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final translation = ref.watch(currentTranslationProvider).value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                hint: 'Choose book and chapter',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    onChoose?.call();
                    showBookPicker(context);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    // Very large text shrinks to fit rather than wrapping.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: 8,
                        children: [
                          Text(
                            place.title,
                            style: AppType.serif(
                              size: _titleSize,
                              weight: FontWeight.w500,
                              color: colors.text,
                            ),
                          ),
                          Text(
                            translation?.abbreviation ?? '',
                            style: AppType.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              letterSpacing: 0.75,
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (onPlay != null) ...[
            Semantics(
              button: true,
              label: 'Listen to this chapter',
              excludeSemantics: true,
              onTap: onPlay,
              child: InkResponse(
                onTap: onPlay,
                radius: 22,
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: PlaySign(color: colors.accent),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (onVoices != null)
            Semantics(
              button: true,
              label: 'Voices',
              excludeSemantics: true,
              onTap: onVoices,
              child: InkResponse(
                onTap: onVoices,
                radius: 22,
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: StrokeIcon(
                      StrokeIcon.voice,
                      color: colors.text,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: 'Reading settings',
            excludeSemantics: true,
            onTap: () => showReadingSettings(context),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => showReadingSettings(context),
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: Text(
                    'Aa',
                    textScaler: TextScaler.noScaling,
                    style: AppType.serif(size: 18, color: colors.text),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
