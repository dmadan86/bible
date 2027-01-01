import 'dart:async';
import 'dart:isolate';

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
import '../widgets/round_button.dart';
import '../widgets/stroke_icon.dart';
import '../widgets/verse_row.dart';
import 'reference_query.dart';

typedef _Found = ({Reference? place, SearchResults verses});

/// Searches the translation in the file at [path]. Common words take long to
/// rank, so this is done beside the app and not in it.
typedef Searcher = Future<SearchResults> Function(String path, String words);

Future<SearchResults> _searchBeside(String path, String words) =>
    Isolate.run(() {
      final bible = BibleDatabase.open(path);
      try {
        return bible.search(words);
      } finally {
        bible.close();
      }
    });

final searcherProvider = Provider<Searcher>((ref) => _searchBeside);

/// What was found for some words in the current translation.
final _searchProvider = FutureProvider.autoDispose.family<_Found, String>((
  ref,
  words,
) async {
  final database = await ref.watch(bibleProvider.future);
  var place = parseTypedReference(words);
  if (place?.verse != null && database.verseText(place!) == null) {
    place = place.wholeChapter;
  }
  final search = ref.watch(searcherProvider);
  return (place: place, verses: await search(database.path, words));
});

/// Finds verses by their words, and places by their name.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  Timer? _pause;

  /// The words searched for, which trail the typing a little.
  String _words = '';

  /// What was found before, which stays until there is something newer.
  _Found? _found;

  @override
  void dispose() {
    _pause?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 250), () => _search(text));
  }

  void _search(String text) {
    _pause?.cancel();
    // A single letter would find most of the Bible.
    final words = text.trim().length < 2 ? '' : text.trim();
    if (words != _words) setState(() => _words = words);
  }

  void _open(Reference place) {
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(readerProvider.notifier).goTo(place);
    context.go(Destination.read.path);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final found = _found = _words.isEmpty
        ? null
        : ref.watch(_searchProvider(_words)).value ?? _found;
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
                child: Row(
                  spacing: 8,
                  children: [
                    RoundButton(
                      label: 'Back',
                      shapes: StrokeIcon.back,
                      onTap: () => context.go(Destination.home.path),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        autofocus: true,
                        autocorrect: false,
                        textInputAction: TextInputAction.search,
                        cursorColor: colors.accent,
                        style: AppType.sans(size: 16, color: colors.text),
                        decoration: InputDecoration(
                          hintText: 'Words, or a place like John 3:16',
                          hintStyle: AppType.sans(
                            size: 16,
                            color: colors.textMuted,
                          ),
                          filled: true,
                          fillColor: colors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: _typed,
                        onSubmitted: _search,
                      ),
                    ),
                  ],
                ),
              ),
              if (found != null) Expanded(child: _Results(found, _open)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.found, this.onOpen);

  final _Found found;
  final ValueChanged<Reference> onOpen;

  static String _count(int number) =>
      '$number'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (:place, verses: SearchResults(:total, :hits)) = found;
    final summary = switch (total) {
      0 => 'No verse has these words.',
      1 => '1 verse',
      _ when total > hits.length =>
        'The best ${hits.length} of ${_count(total)} verses',
      _ => '$total verses',
    };
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (place != null)
          SliverToBoxAdapter(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: () => onOpen(place),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Text(
                    'Go to ${place.title}',
                    style: AppType.sans(
                      size: 16,
                      weight: FontWeight.w600,
                      color: colors.accent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (place == null || total > 0)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  summary,
                  style: AppType.sans(size: 13, color: colors.textMuted),
                ),
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 30),
          sliver: SliverList.builder(
            itemCount: hits.length,
            itemBuilder: (context, index) {
              final hit = hits[index];
              return VerseRow(
                title: hit.place.title,
                text: hit.text,
                emphasis: hit.matches,
                onTap: () => onOpen(hit.place),
              );
            },
          ),
        ),
      ],
    );
  }
}
