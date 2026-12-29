import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/bookmark.dart';
import '../user/verse_marks.dart';
import '../widgets/app_sheet.dart';
import '../widgets/bookmark_sign.dart';
import '../widgets/sheet_parts.dart';

/// Bookmarks those of [verses] that aren't yet, and offers other looks for all
/// of them. The sheet is called after [title].
Future<void> showBookmark(
  BuildContext context,
  WidgetRef ref,
  List<Reference> verses, {
  required String title,
}) {
  for (final verse in verses) {
    if (!(ref.read(marksProvider)[verse]?.bookmarked ?? false)) {
      ref.read(marksProvider.notifier).addBookmark(verse);
    }
  }
  return showAppSheet(context, builder: (_) => _Bookmark(verses, title));
}

/// Saves with every change, so closing the sheet in any way loses nothing.
class _Bookmark extends ConsumerStatefulWidget {
  const _Bookmark(this.verses, this.title);

  final List<Reference> verses;
  final String title;

  @override
  ConsumerState<_Bookmark> createState() => _BookmarkState();
}

class _BookmarkState extends ConsumerState<_Bookmark> {
  static final _suggested = [
    for (final emoji in ['❤️', '⭐', '🙏', '🔥', '✝️', '🕊️', '📖', '💡'])
      BookmarkLook.lastCharacterOf(emoji)!,
  ];

  final _own = TextEditingController();

  /// The suggestions, and whatever else is in use. Kept while the sheet is
  /// open, so that no button moves away from under a finger.
  late final _emoji = {
    ..._suggested,
    for (final marks in ref.read(marksProvider).values)
      if (marks.bookmark case final look? when look.emoji != null) look,
  }.toList();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _choose(BookmarkLook look) {
    _own.clear();
    _set(look);
  }

  void _set(BookmarkLook look) {
    for (final verse in widget.verses) {
      ref.read(marksProvider.notifier).setBookmark(verse, look);
    }
  }

  void _type(String text) {
    final look = BookmarkLook.lastCharacterOf(text);
    if (look == null) return;
    final emoji = look.emoji!;
    // One character is all there is room for, so the latest takes over.
    if (text != emoji) {
      _own.value = TextEditingValue(
        text: emoji,
        selection: TextSelection.collapsed(offset: emoji.length),
      );
    }
    _set(look);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final look = ref.watch(
      marksProvider.select((marks) {
        final looks = {for (final v in widget.verses) marks[v]?.bookmark};
        return looks.length == 1 ? looks.single : null;
      }),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          SheetTitle('Bookmark on ${widget.title}'),
          BookmarkLooks(
            looks: [
              for (final color in MarkColor.values) BookmarkLook.color(color),
            ],
            selected: look,
            onSelected: _choose,
          ),
          BookmarkLooks(looks: _emoji, selected: look, onSelected: _choose),
          TextField(
            controller: _own,
            cursorColor: colors.accent,
            style: AppType.sans(size: 16, color: colors.text),
            decoration: InputDecoration(
              hintText: 'Or type any emoji or letter',
              hintStyle: AppType.sans(size: 16, color: colors.textMuted),
              filled: true,
              fillColor: colors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: _type,
          ),
          SheetButton(
            label: 'Done',
            primary: true,
            onTap: () => Navigator.pop(context),
          ),
          SheetButton(
            label: widget.verses.length == 1
                ? 'Remove bookmark'
                : 'Remove bookmarks',
            onTap: () {
              for (final verse in widget.verses) {
                ref.read(marksProvider.notifier).removeBookmark(verse);
              }
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
