import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../ads/ad_rules.dart';
import '../ads/ad_source.dart';
import '../bible/bible_providers.dart';
import '../device/crash_reports.dart';
import '../theme/accent_theme.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/app_sheet.dart';
import '../widgets/choice_chips.dart';
import '../widgets/sheet_parts.dart';
import '../widgets/stroke_icon.dart';
import 'settings.dart';

Future<void> showReadingSettings(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _ReadingSettings());

/// What the app may send. Only where there is a choice.
Future<void> showPrivacyChoices(BuildContext context) => showAppSheet(
  context,
  builder: (_) => const Padding(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 24),
    child: PrivacyChoices(),
  ),
);

Future<void> showTranslations(BuildContext context) =>
    showAppSheet(context, builder: (_) => const _Translations());

/// The Bibles on this device.
class _Translations extends ConsumerWidget {
  const _Translations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translations = ref.watch(translationsProvider).value ?? const [];
    final chosen = ref.watch(settingsProvider.select((s) => s.translationId));
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetTitle('Bible'),
          const SizedBox(height: 6),
          for (final translation in translations)
            Semantics(
              container: true,
              button: true,
              selected: translation.id == chosen,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  ref
                      .read(settingsProvider.notifier)
                      .setTranslation(translation.id);
                  Navigator.pop(context);
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          translation.name,
                          style: AppType.sans(
                            size: 15,
                            height: 1.3,
                            color: colors.text,
                          ),
                        ),
                      ),
                      Text(
                        translation.abbreviation,
                        style: AppType.sans(size: 13, color: colors.textMuted),
                      ),
                      SizedBox.square(
                        dimension: 18,
                        child: translation.id == chosen
                            ? StrokeIcon(StrokeIcon.check, color: colors.accent)
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReadingSettings extends StatelessWidget {
  const _ReadingSettings();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [ReadingChoices(), PrivacyChoices()],
    ),
  );
}

/// How the text looks and moves.
class ReadingChoices extends ConsumerWidget {
  const ReadingChoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SettingsLabel('Moving through the text'),
        ChoiceChips(
          values: ReadingMode.values,
          selected: settings.readingMode,
          label: (mode) => mode.label,
          onSelected: controller.setReadingMode,
        ),
        const SizedBox(height: 8),
        Text(
          settings.readingMode.description,
          style: AppType.sans(size: 13, height: 1.35, color: colors.textMuted),
        ),
        const SettingsLabel('Text size'),
        Row(
          spacing: 8,
          children: [
            _SizeButton(
              label: 'Smaller text',
              size: 15,
              onPressed: settings.textSize > Settings.minTextSize
                  ? () => controller.setTextSize(settings.textSize - 1)
                  : null,
            ),
            Semantics(
              liveRegion: true,
              label: 'Text size ${settings.textSize}',
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 32),
                child: Text(
                  '${settings.textSize}',
                  textAlign: TextAlign.center,
                  style: AppType.sans(size: 15, color: colors.text),
                ),
              ),
            ),
            _SizeButton(
              label: 'Larger text',
              size: 22,
              onPressed: settings.textSize < Settings.maxTextSize
                  ? () => controller.setTextSize(settings.textSize + 1)
                  : null,
            ),
          ],
        ),
        const SettingsLabel('Look'),
        ChoiceChips(
          values: Look.values,
          selected: settings.look,
          label: (look) => look.label,
          onSelected: controller.setLook,
        ),
        const SettingsLabel('Accent'),
        ChoiceChips(
          values: AccentTheme.values,
          selected: settings.accent,
          label: (accent) => accent.label,
          onSelected: controller.setAccent,
        ),
      ],
    );
  }
}

/// What the app may send, where there is a choice.
class PrivacyChoices extends ConsumerWidget {
  const PrivacyChoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ref.watch(crashReporterProvider).available) ...[
          const SettingsLabel('Crash reports'),
          ChoiceChips(
            values: const [false, true],
            selected: ref.watch(crashReportsProvider),
            label: (on) => on ? 'Send' : "Don't send",
            onSelected: (on) =>
                ref.read(crashReportsProvider.notifier).agree(to: on).ignore(),
          ),
          const SizedBox(height: 8),
          Text(
            'When the app crashes, sends where in the app it happened and '
            'the kind of device. Never your notes or what you read.',
            style: AppType.sans(
              size: 13,
              height: 1.35,
              color: colors.textMuted,
            ),
          ),
        ],
        if (ref.watch(adPrivacyChoicesProvider).value ?? false) ...[
          const SettingsLabel('Ads'),
          SheetButton(
            label: 'Change your privacy choices',
            onTap: () =>
                ref.read(adSourceProvider).showPrivacyChoices().ignore(),
          ),
        ],
      ],
    );
  }
}

/// Stands over a group of settings.
class SettingsLabel extends StatelessWidget {
  const SettingsLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: AppType.sans(size: 14, color: AppColors.of(context).textMuted),
        ),
      ),
    );
  }
}

class _SizeButton extends StatelessWidget {
  const _SizeButton({
    required this.label,
    required this.size,
    required this.onPressed,
  });

  final String label;
  final double size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: colors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Text(
                'A',
                textScaler: TextScaler.noScaling,
                style: AppType.serif(
                  size: size,
                  color: onPressed == null ? colors.track : colors.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
