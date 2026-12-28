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

/// Bookmarks [verse], if it isn't yet, and offers other looks for it.
Future<void> showBookmark(
  BuildContext context,
  WidgetRef ref,
  Reference verse,
) {
  if (!(ref.read(marksProvider)[verse]?.bookmarked ?? false)) {
    ref.read(marksProvider.notifier).addBookmark(verse);
  }
  return showAppSheet(context, builder: (_) => _Bookmark(verse));
}

/// Saves with every change, so closing the sheet in any way loses nothing.
class _Bookmark extends ConsumerStatefulWidget {
  const _Bookmark(this.verse);

  final Reference verse;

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
    ref.read(marksProvider.notifier).setBookmark(widget.verse, look);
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
    ref.read(marksProvider.notifier).setBookmark(widget.verse, look);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final look = ref.watch(
      marksProvider.select((marks) => marks[widget.verse]?.bookmark),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          SheetTitle('Bookmark on ${widget.verse.title}'),
          BookmarkLooks(
            looks: [
              for (final color in BookmarkColor.values)
                BookmarkLook.color(color),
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
            label: 'Remove bookmark',
            onTap: () {
              ref.read(marksProvider.notifier).removeBookmark(widget.verse);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
