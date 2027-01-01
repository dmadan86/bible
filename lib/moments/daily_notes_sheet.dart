import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../device/daily_widget.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/reminders.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/sheet_parts.dart';
import 'daily_notes.dart';

/// Whether and when a verse is sent every day.
Future<void> showDailyNotes(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _DailyNotes());

class _DailyNotes extends ConsumerWidget {
  const _DailyNotes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final times = ref.watch(dailyNotesProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const SheetTitle('A verse every day'),
          Text(
            'A quiet notification with the verse. Nothing leaves your device.',
            style: AppType.sans(
              size: 14,
              height: 1.4,
              color: AppColors.of(context).textMuted,
            ),
          ),
          _TimeRow(
            label: 'In the morning',
            minutes: times.morning,
            usual: DailyTimes.usualMorning,
            evening: false,
          ),
          _TimeRow(
            label: 'In the evening',
            minutes: times.evening,
            usual: DailyTimes.usualEvening,
            evening: true,
          ),
          if (ref.watch(canAddWidgetProvider).value ?? false)
            SheetButton(
              label: 'Put it on the home screen',
              spoken: 'Put the verse of the day on the home screen',
              onTap: () async {
                final say = appMessenger(context);
                final navigator = Navigator.of(context);
                final added = await ref
                    .read(dailyWidgetProvider)
                    .add()
                    .onError<Exception>((_, _) => false);
                if (navigator.mounted && context.mounted) navigator.pop();
                if (!added) say("The home screen didn't take the verse.");
              },
            )
          else if (ref.watch(dailyWidgetProvider).works)
            Text(
              'It can be on your home screen too. Hold an empty place there, '
              'then look for Bible Waves among the widgets.',
              style: AppType.sans(
                size: 14,
                height: 1.5,
                color: AppColors.of(context).textMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _TimeRow extends ConsumerWidget {
  const _TimeRow({
    required this.label,
    required this.minutes,
    required this.usual,
    required this.evening,
  });

  final String label;
  final int? minutes;
  final int usual;
  final bool evening;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);

    Future<void> set(int? minutes) async {
      final say = appMessenger(context);
      final navigator = Navigator.of(context);
      final result = await ref
          .read(dailyNotesProvider.notifier)
          .set(evening: evening, minutes: minutes);
      if (result == ReminderResult.set) return;
      // A message would be hidden behind the sheet.
      if (navigator.mounted && context.mounted) navigator.pop();
      say(
        result == ReminderResult.notAllowed
            ? 'Notifications are off for this app. '
                  "Turn them on in your device's settings."
            : "The daily verse couldn't be set.",
      );
    }

    Future<void> choose(int now) async {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: now ~/ 60, minute: now % 60),
      );
      if (time != null && context.mounted) {
        await set(time.hour * 60 + time.minute);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            label,
            style: AppType.sans(
              size: 16,
              height: 1.3,
              weight: FontWeight.w500,
              color: colors.text,
            ),
          ),
          value: minutes != null,
          activeTrackColor: colors.accent,
          activeThumbColor: colors.onAccent,
          inactiveTrackColor: colors.track,
          inactiveThumbColor: colors.textMuted,
          onChanged: (on) => set(on ? usual : null),
        ),
        if (minutes case final minutes?)
          Builder(
            builder: (context) {
              final time = MaterialLocalizations.of(context).formatTimeOfDay(
                TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
                alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                  context,
                ),
              );
              return SheetButton(
                label: 'At $time. Change',
                spoken: '$label, at $time. Change the time',
                onTap: () => choose(minutes),
              );
            },
          ),
      ],
    );
  }
}
