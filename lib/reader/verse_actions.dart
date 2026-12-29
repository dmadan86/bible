import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../device/calendar.dart';
import '../theme/app_colors.dart';
import '../user/bookmark.dart';
import '../user/verse_marks.dart';
import '../widgets/app_message.dart';
import '../widgets/bookmark_sign.dart';
import '../widgets/stroke_icon.dart';
import 'bookmark_sheet.dart';
import 'compare_sheet.dart';
import 'note_sheet.dart';
import 'reminder_sheets.dart';
import 'share_sheet.dart';

/// What can be done with the selected verse: eight buttons in one row.
class VerseActions extends ConsumerWidget {
  const VerseActions({required this.verse, super.key});

  /// Including the space underneath.
  static const height = 66.0;

  final Reference verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marks = ref.watch(
      marksProvider.select((marks) => marks[verse] ?? VerseMarks.none),
    );
    final controller = ref.read(marksProvider.notifier);
    // Some translations leave a verse out, and then there is nothing to send.
    final bible = ref.watch(bibleProvider).value;
    final translation = ref.watch(currentTranslationProvider).value;
    final text = bible
        ?.chapter(verse.book, verse.chapter)
        .verses
        .where((v) => v.number <= verse.verse! && v.last >= verse.verse!)
        .firstOrNull;
    final say = appMessenger(context);

    Future<void> addToCalendar() async {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day, now.hour + 1);
      final phone = switch (Theme.of(context).platform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      };
      try {
        final shown = await ref.read(calendarProvider).propose((
          title: verse.title,
          notes: '${text!.text}\n${verse.title} (${translation!.abbreviation})',
          start: start,
          end: start.add(const Duration(minutes: 30)),
        ));
        // On a phone, false also means that the person changed their mind.
        if (!shown && !phone) say("Your calendar couldn't be opened.");
      } on Exception {
        say("Your calendar couldn't be opened.");
      }
    }

    final ready = text != null && translation != null;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      // Says that the buttons are there once a verse is selected.
      liveRegion: true,
      label: '${verse.title} actions',
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.of(context).surface,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            _Action(
              'Highlight',
              StrokeIcon.pencil,
              active: marks.highlighted,
              onTap: () => controller.toggleHighlight(verse),
            ),
            _Action(
              'Note',
              StrokeIcon.note,
              active: marks.hasNote,
              onTap: () => showNote(context, verse),
            ),
            _Action(
              'Compare',
              StrokeIcon.columns,
              onTap: () => showCompare(context, verse),
            ),
            _Action(
              'Study',
              StrokeIcon.search,
              onTap: () => say("Study isn't ready yet."),
            ),
            _Action(
              'Bookmark',
              StrokeIcon.bookmark,
              active: marks.bookmarked,
              look: marks.bookmark,
              onTap: () => showBookmark(context, ref, verse),
            ),
            _Action(
              'Remind',
              StrokeIcon.bell,
              onTap: ready
                  ? () => showRemindMe(context, verse, text: text.text)
                  : null,
            ),
            _Action(
              'Add to calendar',
              StrokeIcon.calendar,
              onTap: ready ? addToCalendar : null,
            ),
            _Action(
              'Share',
              StrokeIcon.share,
              onTap: ready
                  ? () => showShare(
                      context,
                      place: verse,
                      verse: text,
                      translation: translation.abbreviation,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(
    this.label,
    this.shapes, {
    required this.onTap,
    this.active,
    this.look,
  });

  final String label;
  final String shapes;
  final VoidCallback? onTap;

  /// Whether the verse carries this mark. Null for actions that leave none.
  final bool? active;

  /// Takes the place of the icon, once there is a bookmark.
  final BookmarkLook? look;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final on = active ?? false;
    return Expanded(
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          enabled: onTap != null,
          toggled: active,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: Material(
            color: switch (look) {
              // An emoji keeps its own colours, so it gets a quiet ground.
              BookmarkLook(emoji: _?) => colors.accentTint,
              final look? => look.color.on(colors),
              null => on ? colors.accent : Colors.transparent,
            },
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: onTap,
              child: SizedBox(
                height: 48,
                child: Center(
                  child: switch (look) {
                    final look? => BookmarkSign(look, color: colors.onAccent),
                    null => StrokeIcon(
                      shapes,
                      color: on ? colors.onAccent : colors.text,
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
