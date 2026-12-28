import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/reference.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/reminder.dart';
import '../user/reminders.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/sheet_parts.dart';

/// Sets a reminder for one verse. [text] is what the notification will say.
Future<void> showRemindMe(
  BuildContext context,
  Reference verse, {
  required String text,
}) => showAppSheet(context, builder: (_) => _RemindMe(verse, text));

/// Every reminder still to come.
Future<void> showReminders(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _Reminders());

String _format(BuildContext context, DateTime at) {
  final words = MaterialLocalizations.of(context);
  final time = words.formatTimeOfDay(
    TimeOfDay.fromDateTime(at),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${words.formatMediumDate(at)}, $time';
}

class _RemindMe extends ConsumerWidget {
  const _RemindMe(this.verse, this.text);

  final Reference verse;
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final tonight = DateTime(now.year, now.month, now.day, 20);
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 8);

    Future<void> set(DateTime at) async {
      final say = appMessenger(context);
      final when = _format(context, at);
      final navigator = Navigator.of(context);
      final result = await ref
          .read(remindersProvider.notifier)
          .add(verse, at, text: text);
      if (navigator.mounted && context.mounted) navigator.pop();
      say(switch (result) {
        ReminderResult.set => 'Reminder set for $when.',
        ReminderResult.notAllowed =>
          'Notifications are off for this app. '
              "Turn them on in your device's settings.",
        ReminderResult.failed => "The reminder couldn't be set.",
      });
    }

    Future<void> choose() async {
      final day = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: now,
        lastDate: DateTime(now.year + 5, now.month, now.day),
      );
      if (day == null || !context.mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 8, minute: 0),
      );
      if (time == null || !context.mounted) return;
      final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
      if (at.isAfter(DateTime.now())) {
        await set(at);
      } else {
        appMessenger(context)('That time has passed. Choose a later one.');
        Navigator.pop(context);
      }
    }

    final mine = [
      for (final reminder in ref.watch(remindersProvider))
        if (reminder.verse == verse) reminder,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          SheetTitle('Remind me of ${verse.title}'),
          for (final reminder in mine) _ReminderRow(reminder, title: false),
          if (tonight.isAfter(now))
            SheetButton(
              label: 'Tonight, ${_time(context, tonight)}',
              onTap: () => set(tonight),
            ),
          SheetButton(
            label: 'Tomorrow, ${_time(context, tomorrow)}',
            onTap: () => set(tomorrow),
          ),
          SheetButton(label: 'Choose a day and time', onTap: choose),
        ],
      ),
    );
  }

  static String _time(BuildContext context, DateTime at) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(at),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
}

class _Reminders extends ConsumerStatefulWidget {
  const _Reminders();

  @override
  ConsumerState<_Reminders> createState() => _RemindersState();
}

class _RemindersState extends ConsumerState<_Reminders> {
  @override
  void initState() {
    super.initState();
    // Some may have gone off since the list was last read.
    Future.microtask(() {
      if (mounted) ref.read(remindersProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reminders = ref.watch(remindersProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const SheetTitle('Reminders'),
          if (reminders.isEmpty)
            Text(
              'No reminders. To set one, tap a verse and then the bell.',
              style: AppType.sans(
                size: 14,
                height: 1.4,
                color: AppColors.of(context).textMuted,
              ),
            ),
          for (final reminder in reminders) _ReminderRow(reminder),
        ],
      ),
    );
  }
}

class _ReminderRow extends ConsumerWidget {
  const _ReminderRow(this.reminder, {this.title = true});

  final Reminder reminder;
  final bool title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final when = _format(context, reminder.at);
    void remove() =>
        ref.read(remindersProvider.notifier).remove(reminder).ignore();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title)
                Text(
                  reminder.verse.title,
                  style: AppType.sans(
                    size: 16,
                    weight: FontWeight.w500,
                    color: colors.text,
                  ),
                ),
              Text(when, style: AppType.sans(size: 14, color: colors.textDim)),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Remove reminder for ${reminder.verse.title}, $when',
          excludeSemantics: true,
          onTap: remove,
          child: TextButton(onPressed: remove, child: const Text('Remove')),
        ),
      ],
    );
  }
}
