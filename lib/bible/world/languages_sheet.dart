import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../settings/settings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_type.dart';
import '../../widgets/app_message.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/sheet_parts.dart';
import '../../widgets/stroke_icon.dart';
import '../translation.dart';
import 'world_translations.dart';

/// With [read], a new download becomes the translation that is read.
Future<void> showLanguages(BuildContext context, {bool read = true}) =>
    showAppSheet(
      context,
      tall: true,
      builder: (_) => LanguagesSheet(read: read),
    );

/// Every translation there is to download, by language.
class LanguagesSheet extends ConsumerStatefulWidget {
  const LanguagesSheet({this.read = true, super.key});

  final bool read;

  @override
  ConsumerState<LanguagesSheet> createState() => _LanguagesSheetState();
}

class _LanguagesSheetState extends ConsumerState<LanguagesSheet> {
  String _words = '';

  bool _matches(Translation translation) {
    final words = _words.trim().toLowerCase();
    return words.isEmpty ||
        [
          translation.language,
          translation.nativeLanguage,
          translation.name,
        ].any((text) => text.toLowerCase().contains(words));
  }

  Future<void> _download(Translation translation) async {
    final tell = appMessenger(context);
    final settings = ref.read(settingsProvider.notifier);
    final chosen = ref.read(settingsProvider).translationId;
    if (!await ref.read(worldProvider.notifier).download(translation)) {
      return tell('${translation.name} could not be downloaded. Try again.');
    }
    // Opens it, unless another was chosen meanwhile.
    if (mounted &&
        widget.read &&
        ref.read(settingsProvider).translationId == chosen) {
      settings.setTranslation(translation.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final world = ref.watch(worldProvider).value;
    final all = ref.watch(catalogueProvider).value;
    final here = MaterialLocalizations.of(context);
    final code = Localizations.localeOf(context).languageCode;
    final found = [...?all?.where(_matches)];
    // What is on the device comes first, then the language of the device.
    int rank(Translation translation) {
      if (world?.ready.contains(translation.id) ?? false) return 0;
      return translation.locale == code ? 1 : 2;
    }

    final shown = [
      for (var i = 0; i < 3; i++) ...found.where((t) => rank(t) == i),
    ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          sliver: SliverList.list(
            children: [
              const SheetTitle('Languages'),
              const SizedBox(height: 6),
              Text(
                'Download a Bible once, and read it without a connection.',
                style: _small(colors),
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (words) => setState(() => _words = words),
                style: AppType.sans(size: 15, color: colors.text),
                cursorColor: colors.accent,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: here.searchFieldLabel,
                  labelStyle: AppType.sans(size: 15, color: colors.textMuted),
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (all != null && world != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              24 +
                  MediaQuery.paddingOf(context).bottom +
                  MediaQuery.viewInsetsOf(context).bottom,
            ),
            sliver: shown.isEmpty
                ? SliverToBoxAdapter(
                    child: Text(
                      'There is no free Bible for that yet.',
                      style: _small(colors),
                    ),
                  )
                : SliverList.builder(
                    itemCount: shown.length,
                    itemBuilder: (context, i) => _Card(
                      key: ValueKey(shown[i].id),
                      translation: shown[i],
                      ready: world.ready.contains(shown[i].id),
                      progress: world.progress[shown[i].id],
                      onDownload: () => _download(shown[i]),
                    ),
                  ),
          ),
      ],
    );
  }
}

TextStyle _small(AppColors colors) =>
    AppType.sans(size: 13, height: 1.35, color: colors.textMuted);

class _Card extends ConsumerWidget {
  const _Card({
    required this.translation,
    required this.ready,
    required this.progress,
    required this.onDownload,
    super.key,
  });

  final Translation translation;
  final bool ready;
  final double? progress;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final world = ref.read(worldProvider.notifier);
    final open = ref.watch(
      settingsProvider.select((s) => s.translationId == translation.id),
    );
    final Translation(:language, :nativeLanguage, :name) = translation;
    final download = translation.download!;
    final direction = translation.rightToLeft
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          language == nativeLanguage
                              ? language
                              : '$nativeLanguage · $language',
                          style: AppType.sans(
                            size: 16,
                            weight: FontWeight.w600,
                            color: open ? colors.accent : colors.text,
                          ),
                        ),
                      ),
                    ),
                    if (open)
                      Semantics(
                        label: 'Open now',
                        child: StrokeIcon(
                          StrokeIcon.check,
                          color: colors.accent,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(name, textDirection: direction, style: _small(colors)),
              Text(
                '${switch (translation.books) {
                  66 => 'Whole Bible',
                  27 => 'New Testament',
                  1 => '1 book',
                  final count => '$count books',
                }} · ${download.size}',
                style: _small(colors),
              ),
              const SizedBox(height: 10),
              if (progress case final part?) ...[
                Text(
                  // All bytes are in; what is left is unpacking them.
                  part >= 1
                      ? 'Getting it ready'
                      : 'Downloading, ${(part * 100).floor()}%',
                  style: AppType.sans(size: 13, color: colors.text),
                ),
                const SizedBox(height: 8),
                SheetButton(
                  label: 'Cancel',
                  spoken: 'Cancel $name',
                  onTap: () => world.cancel(translation),
                ),
              ] else if (ready) ...[
                if (!open)
                  SheetButton(
                    label: 'Read',
                    spoken: 'Read $name',
                    primary: true,
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setTranslation(translation.id),
                  ),
                SheetButton(
                  label: 'Delete',
                  spoken: 'Delete $name',
                  onTap: () => world.delete(translation),
                ),
              ] else
                SheetButton(
                  label: 'Download',
                  spoken: 'Download $name',
                  primary: true,
                  onTap: onDownload,
                ),
              Semantics(
                link: true,
                child: InkWell(
                  onTap: () => launchUrl(
                    Uri.parse(translation.detailsUrl),
                    mode: LaunchMode.externalApplication,
                  ).ignore(),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${translation.licence} Footnotes are left out.',
                      style: AppType.sans(
                        size: 12,
                        height: 1.35,
                        color: colors.textMuted,
                      ).copyWith(decoration: TextDecoration.underline),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
