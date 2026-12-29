import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account.dart';
import '../app/routes.dart';
import '../bible/bible_database.dart';
import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../reader/reader_controller.dart';
import '../settings/settings.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/bookmark.dart';
import '../user/verse_marks.dart';
import '../widgets/bookmark_sign.dart';
import '../widgets/choice_chips.dart';
import '../widgets/round_button.dart';
import '../widgets/screen_title.dart';
import '../widgets/stroke_icon.dart';
import '../widgets/verse_row.dart';
import 'mine_sheets.dart';

enum _Kind {
  all('All', 'Highlights, bookmarks and notes you make show up here.'),
  highlights('Highlights', 'No highlights yet.'),
  bookmarks('Bookmarks', 'No bookmarks yet.'),
  notes('Notes', 'No notes yet.');

  const _Kind(this.label, this.whenEmpty);

  final String label;
  final String whenEmpty;

  bool includes(VerseMarks marks) => switch (this) {
    all => !marks.isEmpty,
    highlights => marks.highlighted,
    bookmarks => marks.bookmarked,
    notes => marks.hasNote,
  };

  /// When the mark this kind is about was made.
  DateTime? madeAt(VerseMarks marks) => switch (this) {
    all => marks.newestAt,
    highlights => marks.highlightedAt,
    bookmarks => marks.bookmarkedAt,
    notes => marks.notedAt,
  };
}

/// Every verse the reader has marked.
class MineScreen extends ConsumerStatefulWidget {
  const MineScreen({super.key});

  @override
  ConsumerState<MineScreen> createState() => _MineScreenState();
}

class _MineScreenState extends ConsumerState<MineScreen> {
  _Kind _kind = _Kind.all;

  /// Only bookmarks that look like this, or all of them.
  BookmarkLook? _look;

  void _open(Reference verse) {
    ref.read(readerProvider.notifier).goTo(verse);
    context.go(Destination.read.path);
  }

  @override
  Widget build(BuildContext context) {
    final bible = ref.watch(bibleProvider);
    // While another translation opens, the old database is already closed.
    final database = bible.isLoading ? null : bible.value;
    final marks = ref.watch(marksProvider);
    final order = ref.watch(settingsProvider.select((s) => s.mineOrder));
    final looks = _kind == _Kind.bookmarks
        ? _looksIn(marks.values)
        : const <BookmarkLook>[];
    // The last bookmark with the chosen look may be gone by now.
    final look = looks.contains(_look) ? _look : null;
    final marked = [
      for (final entry in marks.entries)
        if (_kind.includes(entry.value) &&
            (look == null || entry.value.bookmark == look))
          entry,
    ]..sort((a, b) => _compare(a, b, order));
    final words = MaterialLocalizations.of(context);
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: ScreenTitle(
                  'Mine',
                  actions: [
                    if (ref.watch(accountGatewayProvider) != null)
                      RoundButton(
                        label: 'Account',
                        shapes: StrokeIcon.person,
                        onTap: () => context.go(AppRoutes.account),
                      ),
                    RoundButton(
                      label: 'Sort. ${order.label}',
                      shapes: StrokeIcon.sort,
                      onTap: () => showMineOrder(context),
                    ),
                    RoundButton(
                      label: 'Backup',
                      shapes: StrokeIcon.backup,
                      onTap: () => showBackup(context),
                    ),
                  ],
                ),
              ),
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
              if (looks.length > 1)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  sliver: SliverToBoxAdapter(
                    child: BookmarkLooks(
                      looks: looks,
                      selected: look,
                      semanticPrefix: 'Only ',
                      // The chosen one, tapped again, shows all of them.
                      onSelected: (tapped) => setState(
                        () => _look = tapped == look ? null : tapped,
                      ),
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
                      final madeAt = _kind.madeAt(marks);
                      final date = madeAt == null
                          ? null
                          : words.formatShortDate(madeAt);
                      return VerseRow(
                        title: verse.title,
                        detail: date,
                        // Some translations leave a verse out.
                        text:
                            database.verseText(verse) ??
                            'This verse is not in this translation.',
                        maxLines: 3,
                        signs: [
                          if (marks.highlight case final color?)
                            _sign(StrokeIcon.pencil, color),
                          if (marks.bookmark case final look?)
                            BookmarkSign(look, size: 13),
                          if (marks.hasNote) _sign(StrokeIcon.note),
                        ],
                        note: marks.note,
                        spoken: [
                          if (date != null) '$date.',
                          ?marks.spokenHighlight,
                          ?marks.spokenBookmark,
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

  Widget _sign(String shapes, [MarkColor color = MarkColor.accent]) =>
      StrokeIcon(shapes, size: 13, color: color.on(AppColors.of(context)));

  /// The looks in use: colours first, then emoji, each in a fixed order.
  static List<BookmarkLook> _looksIn(Iterable<VerseMarks> marks) =>
      {for (final marks in marks) ?marks.bookmark}.toList()..sort((a, b) {
        final byColor = a.color.index.compareTo(b.color.index);
        return switch ((a.emoji, b.emoji)) {
          (null, null) => byColor,
          (null, _) => -1,
          (_, null) => 1,
          (final a?, final b?) => a.compareTo(b),
        };
      });

  int _compare(
    MapEntry<Reference, VerseMarks> a,
    MapEntry<Reference, VerseMarks> b,
    MineOrder order,
  ) {
    final byDate = switch ((_kind.madeAt(a.value), _kind.madeAt(b.value))) {
      (final a?, final b?) => a.compareTo(b),
      _ => 0,
    };
    final result = switch (order) {
      MineOrder.newest => -byDate,
      MineOrder.oldest => byDate,
      MineOrder.bible => 0,
    };
    return result != 0 ? result : _order(a.key).compareTo(_order(b.key));
  }

  static int _order(Reference verse) =>
      BibleDatabase.verseId(verse.book, verse.chapter, verse.verse!);
}
