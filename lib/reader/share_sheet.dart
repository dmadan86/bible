import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../device/sharing.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/sheet_parts.dart';
import 'passage.dart';
import 'verse_card.dart';

Future<void> showShare(
  BuildContext context, {
  required Passage passage,
  required String translation,
}) => showAppSheet(
  context,
  builder: (_) => _Share(VerseCard(passage: passage, translation: translation)),
);

class _Share extends ConsumerStatefulWidget {
  const _Share(this.card);

  final VerseCard card;

  @override
  ConsumerState<_Share> createState() => _ShareState();
}

class _ShareState extends ConsumerState<_Share> {
  final _picture = GlobalKey();

  String get _title => widget.card.passage.title;

  String get _text => widget.card.passage.signed(widget.card.translation);

  Future<void> _share(
    BuildContext button,
    Future<void> Function(Sharing sharing, Rect from) send,
  ) async {
    final say = appMessenger(context);
    final box = button.findRenderObject()! as RenderBox;
    final from = box.localToGlobal(Offset.zero) & box.size;
    try {
      await send(ref.read(sharingProvider), from);
    } on Exception {
      say("The verse couldn't be shared.");
    }
  }

  Future<void> _sendPicture(Sharing sharing, Rect from) async {
    final boundary =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data;
    try {
      data = await image.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      image.dispose();
    }
    final name = _title.replaceAll(RegExp('[ :,–]+'), '-');
    await sharing.image(
      data!.buffer.asUint8List(),
      name: '$name.png',
      from: from,
    );
  }

  @override
  Widget build(BuildContext context) {
    // A long passage would be too small to read as a picture.
    final picture = VerseCard.holds(widget.card.passage);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          SheetTitle('Share $_title'),
          if (picture)
            Center(
              child: Semantics(
                label: 'Picture of $_title',
                image: true,
                excludeSemantics: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: FittedBox(
                      child: RepaintBoundary(key: _picture, child: widget.card),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 4),
          if (picture)
            Builder(
              builder: (button) => SheetButton(
                label: 'Share picture',
                primary: true,
                onTap: () => _share(button, _sendPicture),
              ),
            ),
          Builder(
            builder: (button) => SheetButton(
              label: 'Share text',
              onTap: () => _share(
                button,
                (sharing, from) => sharing.text(_text, from: from),
              ),
            ),
          ),
          SheetButton(
            label: 'Copy text',
            onTap: () async {
              final say = appMessenger(context);
              final navigator = Navigator.of(context);
              await Clipboard.setData(ClipboardData(text: _text));
              if (navigator.mounted && context.mounted) navigator.pop();
              say('Copied.');
            },
          ),
        ],
      ),
    );
  }
}
