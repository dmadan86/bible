import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../device/calendar.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/bookmark.dart';
import '../user/verse_marks.dart';
import '../widgets/app_message.dart';
import '../widgets/bookmark_sign.dart';
import '../widgets/stroke_icon.dart';
import 'bookmark_sheet.dart';
import 'compare_sheet.dart';
import 'highlight_colors.dart';
import 'note_sheet.dart';
import 'passage.dart';
import 'reader_controller.dart';
import 'reminder_sheets.dart';
import 'share_sheet.dart';

/// What can be done with the selected verses: which they are, the colours to
/// highlight them in, and a row of named buttons that runs sideways.
class VerseActions extends ConsumerWidget {
  const VerseActions({required this.verses, super.key});

  static const _titleHeight = 44.0;
  static const _margin = EdgeInsets.fromLTRB(12, 0, 12, 10);
  static const _padding = EdgeInsets.symmetric(vertical: 4);

  /// Leaves the title out where that would cover most of the text, as on a
  /// phone held sideways.
  static bool _isLow(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 500;

  /// Including the space underneath.
  static double heightOf(BuildContext context) =>
      (_isLow(context) ? 0 : _titleHeight) +
      HighlightColors.height +
      _Action.height +
      _padding.vertical +
      _margin.vertical;

  /// At least one, all of them in one chapter.
  final List<Reference> verses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    // Joined, because two lists are never equal.
    ref.watch(
      marksProvider.select(
        (marks) => Object.hashAll([for (final v in verses) marks[v]]),
      ),
    );
    final marks = [
      for (final verse in verses)
        ref.read(marksProvider)[verse] ?? VerseMarks.none,
    ];
    final controller = ref.read(marksProvider.notifier);
    final reader = ref.read(readerProvider.notifier);
    final bible = ref.watch(bibleProvider).value;
    final translation = ref.watch(currentTranslationProvider).value;
    final passage = Passage.of(bible, verses);
    final first = verses.first;
    // Some translations leave a verse out, and then there is nothing to send.
    final firstText = bible?.verseText(first);
    final ready = passage.verses.isNotEmpty && translation != null;
    final say = appMessenger(context);

    final highlights = {for (final mark in marks) mark.highlight};
    final highlight = highlights.length == 1 ? highlights.single : null;
    final looks = {for (final mark in marks) mark.bookmark};
    final bookmark = looks.length == 1 ? looks.single : null;

    Future<void> copy() async {
      await Clipboard.setData(
        ClipboardData(text: passage.signed(translation!.abbreviation)),
      );
      say('Copied.');
    }

    Future<void> addToCalendar() async {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day, now.hour + 1);
      final phone = switch (Theme.of(context).platform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      };
      try {
        final shown = await ref.read(calendarProvider).propose((
          title: passage.title,
          notes: passage.signed(translation!.abbreviation),
          start: start,
          end: start.add(const Duration(minutes: 30)),
        ));
        // On a phone, false also means that the person changed their mind.
        if (!shown && !phone) say("Your calendar couldn't be opened.");
      } on Exception {
        say("Your calendar couldn't be opened.");
      }
    }

    final clear = Semantics(
      button: true,
      label: 'Clear selection',
      excludeSemantics: true,
      onTap: reader.clearSelection,
      child: InkResponse(
        onTap: reader.clearSelection,
        radius: 22,
        child: SizedBox(
          width: 48,
          height: _titleHeight,
          child: Center(
            child: StrokeIcon(StrokeIcon.close, color: colors.textDim),
          ),
        ),
      ),
    );
    final highlighters = HighlightColors(
      selected: highlight,
      // The colour they already have takes it away again.
      onSelected: (color) {
        reader.useSelection();
        for (final verse in verses) {
          controller.setHighlight(verse, color == highlight ? null : color);
        }
      },
    );
    final low = _isLow(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      // Says that the buttons are there once a verse is selected.
      liveRegion: true,
      label: '${passage.title} actions',
      child: Container(
        margin: _margin,
        padding: _padding,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!low)
                SizedBox(
                  height: _titleHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      Expanded(
                        child: ExcludeSemantics(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              passage.title,
                              style: AppType.sans(
                                size: 15,
                                weight: FontWeight.w600,
                                color: colors.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                      clear,
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    Expanded(child: highlighters),
                    if (low) clear,
                  ],
                ),
              ),
              SizedBox(
                height: _Action.height,
                // Not a lazy list: screen readers are told of every button.
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      _Action(
                        'Copy',
                        StrokeIcon.copy,
                        onTap: ready ? copy : null,
                      ),
                      _Action(
                        'Share',
                        StrokeIcon.share,
                        onTap: ready
                            ? () => showShare(
                                context,
                                passage: passage,
                                translation: translation.abbreviation,
                              )
                            : null,
                      ),
                      // A note, a comparison and a reminder are about one
                      // verse. Their sheets say which.
                      _Action(
                        'Note',
                        StrokeIcon.note,
                        active: marks.first.hasNote,
                        onTap: () => showNote(context, first),
                      ),
                      _Action(
                        'Compare',
                        StrokeIcon.columns,
                        onTap: () => showCompare(context, first),
                      ),
                      _Action(
                        'Bookmark',
                        StrokeIcon.bookmark,
                        active: marks.every((mark) => mark.bookmarked),
                        look: bookmark,
                        onTap: () => showBookmark(
                          context,
                          ref,
                          verses,
                          title: passage.title,
                        ),
                      ),
                      _Action(
                        'Remind',
                        StrokeIcon.bell,
                        onTap: firstText == null
                            ? null
                            : () =>
                                  showRemindMe(context, first, text: firstText),
                      ),
                      _Action(
                        'Calendar',
                        StrokeIcon.calendar,
                        spoken: 'Add to calendar',
                        onTap: ready ? addToCalendar : null,
                      ),
                      _Action(
                        'Study',
                        StrokeIcon.search,
                        onTap: () => say("Study isn't ready yet."),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An icon with its name underneath.
class _Action extends ConsumerWidget {
  const _Action(
    this.label,
    this.shapes, {
    required this.onTap,
    this.spoken,
    this.active,
    this.look,
  });

  static const height = 64.0;

  /// On most phones this cuts one button off, which shows that there are more.
  static const _width = 68.0;

  final String label;
  final String shapes;
  final VoidCallback? onTap;

  /// What screen readers say, where [label] is not enough on its own.
  final String? spoken;

  /// Whether the verses carry this mark. Null for actions that leave none.
  final bool? active;

  /// Takes the place of the icon, once there is a bookmark.
  final BookmarkLook? look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final act = onTap;
    final tap = act == null
        ? null
        : () {
            ref.read(readerProvider.notifier).useSelection();
            act();
          };
    final on = active ?? false;
    return Semantics(
      button: true,
      enabled: onTap != null,
      toggled: active,
      label: spoken ?? label,
      excludeSemantics: true,
      onTap: tap,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: tap,
        child: SizedBox(
          width: _width,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              switch (look) {
                final look? => BookmarkSign(look, size: 22),
                null => StrokeIcon(
                  shapes,
                  size: 22,
                  color: on ? colors.accent : colors.text,
                ),
              },
              const SizedBox(height: 6),
              // Large system text sizes shrink to the button, not clip.
              SizedBox(
                height: 16,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppType.sans(
                      size: 12,
                      weight: on ? FontWeight.w600 : FontWeight.w500,
                      color: on ? colors.accent : colors.textDim,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
