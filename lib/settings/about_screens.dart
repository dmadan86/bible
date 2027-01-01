import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_info.dart';
import '../app/routes.dart';
import '../bible/bible_providers.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../voices/voice_pack.dart';
import '../widgets/side_page.dart';
import 'reading_settings_sheet.dart';
import 'settings_screen.dart';

void _visit(String address) => launchUrl(
  Uri.parse(address),
  mode: LaunchMode.externalApplication,
).ignore();

/// Where everything in the app comes from, and on which terms.
class SourcesScreen extends ConsumerWidget {
  const SourcesScreen({required this.from, super.key});

  final Destination from;

  /// Named as `assets/links/manifest.json` has it.
  static const linksName = 'Cross references from OpenBible.info';
  static const linksTerms =
      'Creative Commons Attribution 4.0. Links with no positive votes are '
      'left out, and verses are stored under the numbers of this app.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translations = ref.watch(translationsProvider).value ?? const [];
    return SidePage(
      title: 'Sources and licences',
      onBack: () => context.go(AppRoutes.settings(from)),
      children: [
        const SettingsLabel('Bibles'),
        SettingsRows([
          for (final translation in translations)
            SettingsRow(
              title: translation.name,
              detail: translation.licence,
              onTap: () => _visit(translation.detailsUrl),
            ),
        ]),
        const SettingsLabel('Links between verses'),
        SettingsRows([
          SettingsRow(
            title: linksName,
            detail: linksTerms,
            onTap: () =>
                _visit('https://www.openbible.info/labs/cross-references/'),
          ),
        ]),
        const SettingsLabel('Verses for each day and moment'),
        const _Words(
          'The words beside these verses are by the pastor Charles Spurgeon, '
          'who died in 1892. They are quoted from his three books of daily '
          'readings and are free of copyright. Most verses of the day are '
          'ones he chose for his readers.',
        ),
        const SizedBox(height: 10),
        SettingsRows([
          SettingsRow(
            title: 'The Cheque Book of the Bank of Faith',
            detail: 'Charles Spurgeon. Public domain.',
            onTap: () =>
                _visit('https://archive.org/details/chequebookofbank00spur'),
          ),
          SettingsRow(
            title: 'Morning by Morning and Evening by Evening',
            detail: 'Charles Spurgeon. Public domain.',
            onTap: () => _visit('https://ccel.org/ccel/spurgeon/morneve'),
          ),
          SettingsRow(
            title: 'Bible topics from OpenBible.info',
            detail:
                'Creative Commons Attribution. The votes of its readers '
                'helped to choose verses for moments of life.',
            onTap: () => _visit('https://www.openbible.info/topics'),
          ),
        ]),
        const SettingsLabel('Voices to download'),
        SettingsRows([
          for (final pack in VoicePack.all)
            SettingsRow(
              title: pack.name,
              detail: pack.licence,
              onTap: () => _visit(pack.licenceUrl),
            ),
        ]),
        const SettingsLabel('Pictures'),
        const _Words(
          'The pictures of Bible scenes were made with AI image generators for '
          'this app. They are not photographs, and show how a scene may have '
          'looked.\n\n'
          'The photos on covers of Psalms are free of copyright. They are by '
          'Korney Violin, annabelle r, Bob Wick of the Bureau of Land '
          'Management, and Lindsay Switzer of the US Navy.',
        ),
        const SettingsLabel('Software and fonts'),
        SettingsRows([
          SettingsRow(
            title: 'Open-source licences',
            onTap: () => showLicensePage(
              context: context,
              applicationName: appName,
              applicationVersion: appVersion,
              useRootNavigator: true,
            ),
          ),
        ]),
      ],
    );
  }
}

class _Words extends StatelessWidget {
  const _Words(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppType.sans(
      size: 14,
      height: 1.5,
      color: AppColors.of(context).textDim,
    ),
  );
}

final _policyProvider = FutureProvider<List<String>>((ref) async {
  final text = await rootBundle.loadString('assets/content/privacy.md');
  return [
    for (final part in text.replaceAll('\r\n', '\n').trim().split('\n\n'))
      // The first line is the title, which the page has already.
      if (!part.startsWith('# ')) part,
  ];
});

/// The same words as on the web page that the stores link to.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({required this.from, super.key});

  final Destination from;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SidePage(
    title: 'Privacy policy',
    onBack: () => context.go(AppRoutes.settings(from)),
    children: [
      for (final part in ref.watch(_policyProvider).value ?? const <String>[])
        if (part.startsWith('## '))
          SettingsLabel(part.substring(3))
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Words(part),
          ),
    ],
  );
}
