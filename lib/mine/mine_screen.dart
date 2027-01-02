import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account.dart';
import '../account/account_avatar.dart';
import '../ads/ad_rules.dart';
import '../app/app_info.dart';
import '../app/routes.dart';
import '../bible/bible_providers.dart';
import '../bible/world/languages_sheet.dart';
import '../content/content_providers.dart';
import '../device/crash_reports.dart';
import '../moments/daily_notes.dart';
import '../moments/daily_notes_sheet.dart';
import '../reader/reminder_sheets.dart';
import '../settings/reading_settings_sheet.dart';
import '../settings/settings.dart';
import '../settings/settings_rows.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../user/backups.dart';
import '../user/reminders.dart';
import '../user/verse_marks.dart';
import '../voices/voice_pack.dart';
import '../voices/voices_sheet.dart';
import '../widgets/screen_title.dart';
import '../widgets/stroke_icon.dart';
import 'marked_screen.dart';
import 'mine_sheets.dart';

/// The reader's own place: who they are, the verses they marked, and everything
/// that can be set. Each row tells what it is set to.
class MineScreen extends ConsumerWidget {
  const MineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final translation = (ref.watch(translationsProvider).value ?? const [])
        .where((t) => t.id == settings.translationId)
        .firstOrNull;
    final reminders = ref.watch(remindersProvider).length;
    final backup = ref.watch(backupsProvider);
    final hasPrivacyChoices =
        ref.watch(crashReporterProvider).available ||
        (ref.watch(adPrivacyChoicesProvider).value ?? false);
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 30),
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ScreenTitle('Mine'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Profile(),
                      const SizedBox(height: 20),
                      const _Marked(),
                      const SettingsLabel('Reading'),
                      SettingsRows([
                        SettingsRow(
                          shapes: StrokeIcon.book,
                          title: 'Bible',
                          value: translation?.abbreviation,
                          onTap: () => showTranslations(context),
                        ),
                        if (ref.watch(languagesOfferedProvider))
                          SettingsRow(
                            shapes: StrokeIcon.globe,
                            title: 'Other languages',
                            onTap: () => showLanguages(context),
                          ),
                        SettingsRow(
                          shapes: StrokeIcon.verse,
                          title: 'Text and colours',
                          value: '${settings.look.label}, ${settings.textSize}',
                          onTap: () => showReadingSettings(context),
                        ),
                      ]),
                      const SettingsLabel('Listening and reminders'),
                      SettingsRows([
                        SettingsRow(
                          shapes: StrokeIcon.voice,
                          title: 'Voice',
                          value:
                              VoiceChoice.parse(settings.voice)?.voice.name ??
                              'Device voice',
                          onTap: () => showVoices(context),
                        ),
                        SettingsRow(
                          shapes: StrokeIcon.calendar,
                          title: 'A verse every day',
                          value: ref.watch(dailyNotesProvider).any
                              ? 'On'
                              : 'Off',
                          onTap: () => showDailyNotes(context),
                        ),
                        SettingsRow(
                          shapes: StrokeIcon.bell,
                          title: 'Reminders',
                          value: reminders == 0 ? 'None' : '$reminders',
                          onTap: () => showReminders(context),
                        ),
                      ]),
                      const SettingsLabel('Your data'),
                      SettingsRows([
                        SettingsRow(
                          shapes: StrokeIcon.backup,
                          title: 'Backup and restore',
                          value: backup == null
                              ? 'Never'
                              : MaterialLocalizations.of(context)
                                    .formatShortDate(backup),
                          onTap: () => showBackup(context),
                        ),
                        if (hasPrivacyChoices)
                          SettingsRow(
                            shapes: StrokeIcon.shield,
                            title: 'Privacy choices',
                            onTap: () => showPrivacyChoices(context),
                          ),
                      ]),
                      const SettingsLabel('About'),
                      SettingsRows([
                        SettingsRow(
                          shapes: StrokeIcon.shield,
                          title: 'Privacy policy',
                          onTap: () => context.go(AppRoutes.privacy),
                        ),
                        SettingsRow(
                          shapes: StrokeIcon.note,
                          title: 'Sources and licences',
                          onTap: () => context.go(AppRoutes.sources),
                        ),
                      ]),
                      const SizedBox(height: 20),
                      Text(
                        '$appName $appVersion',
                        textAlign: TextAlign.center,
                        style: AppType.sans(
                          size: 13,
                          color: AppColors.of(context).textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Face and name, and the way to the account where there are accounts.
class _Profile extends ConsumerWidget {
  const _Profile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final hasAccounts = ref.watch(accountGatewayProvider) != null;
    final account = ref.watch(accountProvider).value;
    final small = AppType.sans(size: 13, height: 1.4, color: colors.textMuted);
    final face = Column(
      children: [
        AccountAvatar(account, size: 76),
        const SizedBox(height: 12),
        Text(
          switch (account?.title) {
            null when hasAccounts => 'Sign in',
            null => 'Your Bible',
            '' => 'Signed in',
            final title => title,
          },
          textAlign: TextAlign.center,
          style: AppType.serif(
            size: 22,
            weight: FontWeight.w500,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          account != null
              ? 'See your profile'
              : hasAccounts
              ? 'Everything here also works without an account.'
              : 'Everything here stays on this device.',
          textAlign: TextAlign.center,
          style: small,
        ),
      ],
    );
    if (!hasAccounts) return MergeSemantics(child: face);
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.go(AppRoutes.account),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: face,
        ),
      ),
    );
  }
}

/// How many verses of each kind there are. Each leads to its list.
class _Marked extends ConsumerWidget {
  const _Marked();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marks = ref.watch(marksProvider).values;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final (kind, shapes) in const [
            (MarkKind.highlights, StrokeIcon.pencil),
            (MarkKind.bookmarks, StrokeIcon.bookmark),
            (MarkKind.notes, StrokeIcon.note),
          ])
            Expanded(
              child: _Tile(
                shapes: shapes,
                label: kind.label,
                count: marks.where(kind.includes).length,
                onTap: () => context.go(AppRoutes.verses(kind)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.shapes,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String shapes;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: '$label, $count',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            child: Column(
              children: [
                StrokeIcon(shapes, size: 20, color: colors.accent),
                const SizedBox(height: 8),
                Text(
                  '$count',
                  style: AppType.serif(
                    size: 22,
                    weight: FontWeight.w500,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: AppType.sans(size: 12.5, color: colors.textMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
