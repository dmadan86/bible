import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account.dart';
import '../account/account_avatar.dart';
import '../app/app_info.dart';
import '../app/routes.dart';
import '../bible/bible_providers.dart';
import '../bible/world/languages_sheet.dart';
import '../bible/world/translation_files.dart';
import '../mine/mine_sheets.dart';
import '../moments/daily_notes_sheet.dart';
import '../reader/reminder_sheets.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../voices/voices_sheet.dart';
import '../widgets/choice_chips.dart';
import '../widgets/side_page.dart';
import '../widgets/stroke_icon.dart';
import 'reading_settings_sheet.dart';
import 'settings.dart';

/// Who is signed in, and everything that can be set, in one place.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({required this.from, super.key});

  /// The tab it was opened from.
  final Destination from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translations = ref.watch(translationsProvider).value ?? const [];
    final settings = ref.watch(settingsProvider);
    return SidePage(
      title: 'Profile and settings',
      onBack: () => context.go(from.path),
      children: [
        if (ref.watch(accountGatewayProvider) != null) ...[
          const SizedBox(height: 8),
          _AccountCard(onTap: () => context.go(AppRoutes.account(from))),
        ],
        if (translations.isNotEmpty) ...[
          const SettingsLabel('Bible'),
          ChoiceChips(
            values: translations,
            selected: translations
                .where((t) => t.id == settings.translationId)
                .firstOrNull,
            label: (translation) => translation.abbreviation,
            semanticLabel: (translation) => translation.name,
            onSelected: (translation) => ref
                .read(settingsProvider.notifier)
                .setTranslation(translation.id),
          ),
        ],
        const ReadingChoices(),
        const SettingsLabel('More'),
        SettingsRows([
          if (ref.watch(languagesAvailableProvider))
            SettingsRow(
              shapes: StrokeIcon.book,
              title: 'Bibles in other languages',
              onTap: () => showLanguages(context),
            ),
          SettingsRow(
            shapes: StrokeIcon.voice,
            title: 'Voices for listening',
            onTap: () => showVoices(context),
          ),
          SettingsRow(
            shapes: StrokeIcon.calendar,
            title: 'A verse every day',
            onTap: () => showDailyNotes(context),
          ),
          SettingsRow(
            shapes: StrokeIcon.bell,
            title: 'Reminders',
            onTap: () => showReminders(context),
          ),
          SettingsRow(
            shapes: StrokeIcon.backup,
            title: 'Backup',
            onTap: () => showBackup(context),
          ),
        ]),
        const PrivacyChoices(),
        const SettingsLabel('About'),
        SettingsRows([
          SettingsRow(
            shapes: StrokeIcon.shield,
            title: 'Privacy policy',
            onTap: () => context.go(AppRoutes.privacy(from)),
          ),
          SettingsRow(
            shapes: StrokeIcon.note,
            title: 'Sources and licences',
            onTap: () => context.go(AppRoutes.sources(from)),
          ),
        ]),
        const SizedBox(height: 16),
        Text(
          '$appName $appVersion',
          textAlign: TextAlign.center,
          style: AppType.sans(size: 13, color: AppColors.of(context).textMuted),
        ),
      ],
    );
  }
}

class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final account = ref.watch(accountProvider).value;
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 14,
              children: [
                AccountAvatar(account, size: 52),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 5,
                    children: [
                      Text(
                        switch (account?.title) {
                          null => 'Sign in',
                          '' => 'Signed in',
                          final title => title,
                        },
                        style: AppType.serif(
                          size: 19,
                          weight: FontWeight.w500,
                          color: colors.text,
                        ),
                      ),
                      Text(
                        account == null
                            ? 'Everything here also works without an account.'
                            : 'See your profile',
                        style: AppType.sans(
                          size: 13,
                          height: 1.35,
                          color: colors.textDim,
                        ),
                      ),
                    ],
                  ),
                ),
                StrokeIcon(StrokeIcon.forward, color: colors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rows that belong together, on one surface.
class SettingsRows extends StatelessWidget {
  const SettingsRows(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.of(context).surface,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    ),
  );
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.title,
    required this.onTap,
    this.shapes,
    this.detail,
    super.key,
  });

  final String title;
  final String? detail;
  final String? shapes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            spacing: 14,
            children: [
              if (shapes case final shapes?)
                StrokeIcon(shapes, color: colors.accent),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      title,
                      style: AppType.sans(
                        size: 15,
                        height: 1.3,
                        weight: FontWeight.w500,
                        color: colors.text,
                      ),
                    ),
                    if (detail case final detail?)
                      Text(
                        detail,
                        style: AppType.sans(
                          size: 13,
                          height: 1.4,
                          color: colors.textDim,
                        ),
                      ),
                  ],
                ),
              ),
              StrokeIcon(StrokeIcon.forward, size: 16, color: colors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
