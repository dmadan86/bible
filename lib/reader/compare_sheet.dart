import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_database.dart';
import '../bible/bible_providers.dart';
import '../bible/canon.dart';
import '../bible/chapter.dart';
import '../bible/reference.dart';
import '../bible/translation.dart';
import '../bible/world/languages_sheet.dart';
import '../bible/world/translation_files.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/app_sheet.dart';
import '../widgets/round_button.dart';
import '../widgets/sheet_parts.dart';
import '../widgets/stroke_icon.dart';
import 'scripture_text.dart';

/// One verse in every Bible on the device, one under the other.
Future<void> showCompare(BuildContext context, Reference verse) =>
    showAppSheet(context, tall: true, builder: (_) => _Compare(verse));

/// Open for as long as the sheet shows it.
final _openProvider = FutureProvider.autoDispose
    .family<BibleDatabase, Translation>((ref, translation) async {
      final database = await ref.watch(bibleStoreProvider).open(translation);
      ref.onDispose(database.close);
      return database;
    });

class _Compare extends ConsumerStatefulWidget {
  const _Compare(this.verse);

  final Reference verse;

  @override
  ConsumerState<_Compare> createState() => _CompareState();
}

class _CompareState extends ConsumerState<_Compare> {
  late Reference _verse = widget.verse;

  /// The verse [by] one further on or back, also into the next chapter. Null
  /// at both ends of the Bible.
  Reference? _step(BibleDatabase bible, int by) {
    int lastOf(Reference chapter) =>
        bible.chapter(chapter.book, chapter.chapter).verses.lastOrNull?.last ??
        0;
    final number = _verse.verse! + by;
    if (number >= 1 && number <= lastOf(_verse)) {
      return Reference(_verse.book, _verse.chapter, number);
    }
    var index = Canon.indexOf(_verse.wholeChapter) + by;
    // Some translations have only a part of the Bible.
    while (index >= 0 && index < Canon.chapterCount) {
      final chapter = Canon.chapterAt(index);
      final last = lastOf(chapter);
      if (last > 0) {
        return Reference(chapter.book, chapter.chapter, by > 0 ? 1 : last);
      }
      index += by;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bible = ref.watch(bibleProvider).value;
    final current = ref.watch(currentTranslationProvider).value;
    final all = ref.watch(translationsProvider).value ?? const [];
    // The one being read comes first.
    final shown = [
      ?current,
      for (final translation in all)
        if (translation.id != current?.id) translation,
    ];

    Widget step(String label, String shapes, int by) {
      final to = bible == null ? null : _step(bible, by);
      return to == null
          ? const SizedBox.square(dimension: 48)
          : RoundButton(
              label: label,
              shapes: shapes,
              onTap: () => setState(() => _verse = to),
            );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: SheetTitle(_verse.title),
                ),
              ),
              step('Previous verse', StrokeIcon.back, -1),
              step('Next verse', StrokeIcon.forward, 1),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              for (final translation in shown)
                _Version(
                  key: ValueKey(translation.id),
                  translation: translation,
                  verse: _verse,
                ),
              if (ref.watch(languagesAvailableProvider))
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: SheetButton(
                    label: 'Add a Bible',
                    onTap: () => showLanguages(context, read: false),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Version extends ConsumerWidget {
  const _Version({required this.translation, required this.verse, super.key});

  final Translation translation;
  final Reference verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final style = AppType.serif(size: 18, height: 1.5, color: colors.text);
    final muted = AppType.sans(size: 14, height: 1.5, color: colors.textMuted);
    final open = ref.watch(_openProvider(translation));
    final text = open.value?.verseText(verse);
    final direction = translation.rightToLeft
        ? TextDirection.rtl
        : TextDirection.ltr;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: translation.abbreviation,
                    style: TextStyle(
                      color: colors.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(text: '  ${translation.name}'),
                ],
              ),
              style: AppType.sans(size: 13, color: colors.textMuted),
            ),
            if (text != null)
              Text.rich(
                TextSpan(children: scriptureSpans(text, style)),
                style: style,
                textDirection: direction,
                semanticsLabel: Verse.spoken(text),
              )
            else if (open.hasError)
              Text('This Bible could not be opened.', style: muted)
            else if (open.hasValue)
              Text('This Bible leaves the verse out.', style: muted),
          ],
        ),
      ),
    );
  }
}
