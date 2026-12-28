import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/verse_marks.dart';
import '../widgets/app_sheet.dart';
import '../widgets/sheet_parts.dart';

Future<void> showNote(BuildContext context, Reference verse) =>
    showAppSheet(context, builder: (_) => _Note(verse));

/// Saves with every change, so closing the sheet in any way loses nothing.
class _Note extends ConsumerStatefulWidget {
  const _Note(this.verse);

  final Reference verse;

  @override
  ConsumerState<_Note> createState() => _NoteState();
}

class _NoteState extends ConsumerState<_Note> {
  late final _text = TextEditingController(
    text: ref.read(marksProvider)[widget.verse]?.note,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final marks = ref.read(marksProvider.notifier);
    final hasNote = ref.watch(
      marksProvider.select((marks) => marks[widget.verse]?.hasNote ?? false),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          SheetTitle('Note on ${widget.verse.title}'),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 4,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            cursorColor: colors.accent,
            style: AppType.sans(size: 16, height: 1.5, color: colors.text),
            decoration: InputDecoration(
              hintText: 'Write a note',
              hintStyle: AppType.sans(size: 16, color: colors.textMuted),
              filled: true,
              fillColor: colors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (text) => marks.setNote(widget.verse, text),
          ),
          SheetButton(
            label: 'Done',
            primary: true,
            onTap: () => Navigator.pop(context),
          ),
          if (hasNote)
            SheetButton(
              label: 'Delete note',
              onTap: () {
                marks.setNote(widget.verse, '');
                Navigator.pop(context);
              },
            ),
        ],
      ),
    );
  }
}
