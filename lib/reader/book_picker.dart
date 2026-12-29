import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/bible_database.dart';
import '../bible/bible_providers.dart';
import '../bible/book.dart';
import '../bible/reference.dart';
import '../bible/world/languages_sheet.dart';
import '../bible/world/translation_files.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/app_sheet.dart';
import '../widgets/choice_chips.dart';
import '../widgets/sheet_parts.dart';
import 'reader_controller.dart';

Future<void> showBookPicker(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _BookPicker(), tall: true);

class _BookPicker extends ConsumerStatefulWidget {
  const _BookPicker();

  @override
  ConsumerState<_BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends ConsumerState<_BookPicker> {
  Book? _book;

  void _openBook(Book book) {
    if (book.chapterCount == 1) {
      _openChapter(book, 1);
    } else {
      setState(() => _book = book);
    }
  }

  void _openChapter(Book book, int chapter) {
    ref.read(readerProvider.notifier).goTo(Reference(book, chapter));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final translations = ref.watch(translationsProvider).value ?? const [];
    final current = ref.watch(currentTranslationProvider).value;
    final bible = ref.watch(bibleProvider);
    // While another translation opens, the old database is already closed.
    final database = bible.isLoading ? null : bible.value;
    final book = _book;
    return PopScope(
      canPop: book == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _book = null);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: ChoiceChips(
              values: translations,
              selected: current,
              label: (translation) => translation.abbreviation,
              semanticLabel: (translation) => translation.name,
              onSelected: (translation) => ref
                  .read(settingsProvider.notifier)
                  .setTranslation(translation.id),
            ),
          ),
          if (ref.watch(languagesAvailableProvider))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: SheetButton(
                label: 'More languages',
                onTap: () => showLanguages(context),
              ),
            ),
          Expanded(
            child: book == null
                ? _BookList(
                    key: ValueKey(database?.has(Book.genesis)),
                    database: database,
                    current: ref.watch(readerProvider).place.book,
                    onSelected: _openBook,
                  )
                : _ChapterGrid(
                    book: book,
                    database: database,
                    current: ref.watch(readerProvider).place,
                    onBack: () => setState(() => _book = null),
                    onSelected: (chapter) => _openChapter(book, chapter),
                  ),
          ),
        ],
      ),
    );
  }
}

class _BookList extends StatefulWidget {
  const _BookList({
    required this.database,
    required this.current,
    required this.onSelected,
    super.key,
  });

  /// The translation that is open. Null while it opens.
  final BibleDatabase? database;
  final Book current;
  final ValueChanged<Book> onSelected;

  @override
  State<_BookList> createState() => _BookListState();
}

class _BookListState extends State<_BookList> {
  static const _rowHeight = 48.0;

  /// The books that the translation has.
  late final _rows = <Object>[
    for (final old in [true, false])
      if (Book.values.where(
            (book) =>
                book.isOldTestament == old &&
                (widget.database?.has(book) ?? true),
          )
          case final books when books.isNotEmpty) ...[
        old ? 'Old Testament' : 'New Testament',
        ...books,
      ],
  ];

  /// "Mateo · Matthew", where the translation has a name of its own.
  String _nameOf(Book book) {
    final own = widget.database?.bookNames[book];
    return own == null || own == book.title
        ? book.title
        : '$own · ${book.title}';
  }

  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0);
    final extent = _rowHeight * scale;
    // Opens with the current book in view.
    final scroll = _scroll ??= ScrollController(
      initialScrollOffset:
          math.max(0, _rows.indexOf(widget.current) - 2) * extent,
    );
    return ListView.builder(
      controller: scroll,
      itemExtent: extent,
      itemCount: _rows.length,
      itemBuilder: (context, i) => switch (_rows[i]) {
        final Book book => MergeSemantics(
          child: Semantics(
            button: true,
            selected: book == widget.current,
            child: InkWell(
              onTap: () => widget.onSelected(book),
              child: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _nameOf(book),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.serif(
                    size: 18,
                    color: book == widget.current ? colors.accent : colors.text,
                  ),
                ),
              ),
            ),
          ),
        ),
        final title => Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Semantics(
            header: true,
            child: Text(
              '$title',
              style: AppType.sans(size: 14, color: colors.textMuted),
            ),
          ),
        ),
      },
    );
  }
}

class _ChapterGrid extends StatelessWidget {
  const _ChapterGrid({
    required this.book,
    required this.database,
    required this.current,
    required this.onBack,
    required this.onSelected,
  });

  final Book book;
  final BibleDatabase? database;
  final Reference current;
  final VoidCallback onBack;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'All books',
                onPressed: onBack,
                icon: const BackButtonIcon(),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    book.title,
                    style: AppType.serif(
                      size: 20,
                      weight: FontWeight.w500,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 64,
              mainAxisExtent: 48,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: book.chapterCount,
            itemBuilder: (context, i) {
              final isCurrent =
                  current.book == book && current.chapter == i + 1;
              return Semantics(
                button: true,
                selected: isCurrent,
                label: 'Chapter ${i + 1}',
                excludeSemantics: true,
                onTap: () => onSelected(i + 1),
                child: Material(
                  color: isCurrent ? colors.accent : colors.surface,
                  borderRadius: BorderRadius.circular(6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => onSelected(i + 1),
                    child: Center(
                      child: FittedBox(
                        child: Text(
                          '${i + 1}',
                          style: AppType.sans(
                            size: 15,
                            weight: FontWeight.w500,
                            color: isCurrent ? colors.onAccent : colors.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
