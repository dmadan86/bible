import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_database.dart';
import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../reader/reader_controller.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/verse_marks.dart';
import '../widgets/choice_chips.dart';
import '../widgets/screen_title.dart';
import '../widgets/stroke_icon.dart';
import '../widgets/verse_row.dart';

enum _Kind {
  all('All', 'Highlights, bookmarks and notes you make show up here.'),
  highlights('Highlights', 'No highlights yet.'),
  bookmarks('Bookmarks', 'No bookmarks yet.'),
  notes('Notes', 'No notes yet.');

  const _Kind(this.label, this.whenEmpty);

  final String label;
  final String whenEmpty;

  bool includes(VerseMarks marks) => switch (this) {
    all => marks != VerseMarks.none,
    highlights => marks.highlighted,
    bookmarks => marks.bookmarked,
    notes => marks.hasNote,
  };
}

/// Every verse the reader has marked, in the order of the Bible.
class MineScreen extends ConsumerStatefulWidget {
  const MineScreen({super.key});

  @override
  ConsumerState<MineScreen> createState() => _MineScreenState();
}

class _MineScreenState extends ConsumerState<MineScreen> {
  _Kind _kind = _Kind.all;

  void _open(Reference verse) {
    ref.read(readerProvider.notifier).goTo(verse);
    context.go(Destination.read.path);
  }

  @override
  Widget build(BuildContext context) {
    final bible = ref.watch(bibleProvider);
    // While another translation opens, the old database is already closed.
    final database = bible.isLoading ? null : bible.value;
    final marked = [
      for (final entry in ref.watch(marksProvider).entries)
        if (_kind.includes(entry.value)) entry,
    ]..sort((a, b) => _order(a.key).compareTo(_order(b.key)));
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: ScreenTitle('Mine')),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: ChoiceChips(
                    values: _Kind.values,
                    selected: _kind,
                    label: (kind) => kind.label,
                    onSelected: (kind) => setState(() => _kind = kind),
                  ),
                ),
              ),
              if (marked.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      _kind.whenEmpty,
                      style: AppType.sans(
                        size: 14,
                        height: 1.5,
                        color: AppColors.of(context).textMuted,
                      ),
                    ),
                  ),
                )
              else if (database != null)
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 30),
                  sliver: SliverList.builder(
                    itemCount: marked.length,
                    itemBuilder: (context, index) {
                      final MapEntry(key: verse, value: marks) = marked[index];
                      return VerseRow(
                        title: verse.title,
                        // Some translations leave a verse out.
                        text:
                            database.verseText(verse) ??
                            'This verse is not in this translation.',
                        maxLines: 3,
                        signs: [
                          if (marks.highlighted) StrokeIcon.pencil,
                          if (marks.bookmarked) StrokeIcon.bookmark,
                          if (marks.hasNote) StrokeIcon.note,
                        ],
                        note: marks.note,
                        spoken: [
                          if (marks.highlighted) 'Highlighted.',
                          if (marks.bookmarked) 'Bookmarked.',
                          if (marks.hasNote) 'Note: ${marks.note}',
                        ].join(' '),
                        onTap: () => _open(verse),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static int _order(Reference verse) =>
      BibleDatabase.verseId(verse.book, verse.chapter, verse.verse!);
}
