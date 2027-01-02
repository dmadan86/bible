import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/backups.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/choice_chips.dart';
import '../widgets/sheet_parts.dart';

Future<void> showMineOrder(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _Order());

Future<void> showBackup(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _Backup());

class _Order extends ConsumerWidget {
  const _Order();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        const SheetTitle('Sort by'),
        ChoiceChips(
          values: MineOrder.values,
          selected: ref.watch(settingsProvider.select((s) => s.mineOrder)),
          label: (order) => order.label,
          onSelected: (order) {
            ref.read(settingsProvider.notifier).setMineOrder(order);
            Navigator.pop(context);
          },
        ),
      ],
    ),
  );
}

class _Backup extends ConsumerWidget {
  const _Backup();

  static String _count(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';

  static String _told(Restored restored) => [
    switch ((restored.marks, restored.reminders)) {
      (0, 0) when !restored.remindersRefused =>
        'Everything in that backup is already here.',
      (0, 0) => 'Nothing else was missing.',
      (final marks, 0) => 'Brought back ${_count(marks, 'mark', 'marks')}.',
      (0, final reminders) =>
        'Brought back ${_count(reminders, 'reminder', 'reminders')}.',
      (final marks, final reminders) =>
        'Brought back ${_count(marks, 'mark', 'marks')} and '
            '${_count(reminders, 'reminder', 'reminders')}.',
    },
    if (restored.remindersRefused)
      "Some reminders couldn't be set. Check that notifications are on for "
          'this app.',
  ].join(' ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(backupsProvider);
    final backups = ref.read(backupsProvider.notifier);
    final say = appMessenger(context);
    final style = AppType.sans(
      size: 14,
      height: 1.5,
      color: AppColors.of(context).textMuted,
    );

    Future<void> save() async {
      Navigator.pop(context);
      try {
        if (await backups.save()) say('Backup saved.');
      } on Exception {
        say("The backup couldn't be saved.");
      }
    }

    Future<void> restore() async {
      Navigator.pop(context);
      try {
        final restored = await backups.restore();
        if (restored != null) say(_told(restored));
      } on RestoreProblem catch (problem) {
        say(switch (problem) {
          RestoreProblem.notABackup => "That file isn't a backup of this app.",
          RestoreProblem.tooNew =>
            'That backup was made by a newer version. Update the app first.',
          RestoreProblem.failed => "The backup couldn't be opened.",
        });
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          const SheetTitle('Backup and restore'),
          Text(
            'Saves your highlights, bookmarks, notes, reminders and reading '
            'places to one file. Anyone who opens it can read your notes, so '
            'keep it somewhere private.',
            style: style,
          ),
          Text(
            last == null
                ? 'No backup made on this device yet.'
                : 'Last backup: '
                      '${MaterialLocalizations.of(context).formatShortDate(last)}',
            style: style,
          ),
          SheetButton(label: 'Save a backup', primary: true, onTap: save),
          SheetButton(label: 'Restore from a backup', onTap: restore),
          Text(
            'Restoring only adds. If a verse has two versions of a note or '
            'bookmark, the one changed last stays.',
            style: style,
          ),
        ],
      ),
    );
  }
}
