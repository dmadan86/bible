import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads/ad_rules.dart';
import '../ads/ad_source.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/play_sign.dart';
import '../widgets/sheet_parts.dart';
import '../widgets/stroke_icon.dart';
import 'clip_player.dart';
import 'voice_pack.dart';
import 'voices.dart';

Future<void> showVoices(BuildContext context) =>
    showAppSheet(context, tall: true, builder: (_) => const VoicesSheet());

/// All voices, each with a sample to hear before anything is downloaded.
class VoicesSheet extends ConsumerStatefulWidget {
  const VoicesSheet({super.key});

  @override
  ConsumerState<VoicesSheet> createState() => _VoicesSheetState();
}

class _VoicesSheetState extends ConsumerState<VoicesSheet> {
  late final ClipPlayer _player;

  /// The sample that is playing.
  String? _sample;

  @override
  void initState() {
    super.initState();
    _player = ref.read(clipPlayerProvider);
  }

  @override
  void dispose() {
    _player.stop().ignore();
    super.dispose();
  }

  Future<void> _toggle(String sample) async {
    if (_sample == sample) {
      setState(() => _sample = null);
      return _player.stop();
    }
    final tell = appMessenger(context);
    setState(() => _sample = sample);
    try {
      await _player.playAsset(sample);
    } on Object {
      tell('The sample could not be played.');
    }
    if (mounted && _sample == sample) setState(() => _sample = null);
  }

  /// The pack whose ad is on its way or on the screen.
  VoicePack? _advertised;

  bool _asksForAd(VoicePack pack) =>
      ref.read(adSourceProvider).available &&
      ref.read(adRulesProvider).asksForAd(pack);

  Future<void> _watch(VoicePack pack) async {
    if (_advertised != null) return;
    final tell = appMessenger(context);
    final source = ref.read(adSourceProvider);
    final rules = ref.read(adRulesProvider);
    setState(() {
      _advertised = pack;
      _sample = null;
    });
    RewardResult result;
    try {
      await _player.stop();
      result = await source.showRewarded();
    } on Object {
      result = RewardResult.unavailable;
    }
    if (result == RewardResult.earned) rules.unlock(pack);
    if (!mounted) return;
    setState(() => _advertised = null);
    switch (result) {
      case RewardResult.earned:
        await _download(pack);
      case RewardResult.closed:
        tell('Watch the ad to the end to download ${pack.name}.');
      case RewardResult.unavailable:
        // Not the reader's fault, so it does not cost them the voice.
        tell('There is no ad right now, so ${pack.name} is free this time.');
        await _download(pack);
    }
  }

  Future<void> _download(VoicePack pack) async {
    final tell = appMessenger(context);
    final settings = ref.read(settingsProvider.notifier);
    final chosen = ref.read(settingsProvider).voice;
    if (!await ref.read(voicesProvider.notifier).download(pack)) {
      return tell('${pack.name} could not be downloaded. Try again later.');
    }
    // One voice needs no choosing, unless another was chosen meanwhile.
    if (pack.voices.length == 1 && mounted) {
      if (ref.read(settingsProvider).voice == chosen) {
        settings.setVoice('${VoiceChoice(pack, pack.voices.single)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final voices = ref.watch(voicesProvider).value;
    final chosen = VoiceChoice.parse(
      ref.watch(settingsProvider.select((s) => s.voice)),
    );
    final settings = ref.read(settingsProvider.notifier);
    final ready = voices?.ready ?? const {};
    final current = ready.contains(chosen?.pack) ? chosen : null;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        const SheetTitle('Voices'),
        const SizedBox(height: 6),
        Text(
          'Hear a sample first. A voice you download works without a '
          'connection, and what you listen to stays on this device.',
          style: _small(colors),
        ),
        const SizedBox(height: 16),
        _Card(
          children: [
            _VoiceRow(
              name: "This device's voice",
              selected: current == null,
              onChoose: () => settings.setVoice(null),
            ),
          ],
        ),
        for (final pack in VoicePack.all)
          _Card(
            key: ValueKey(pack.id),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      header: true,
                      child: Text(
                        pack.name,
                        style: AppType.sans(
                          size: 16,
                          weight: FontWeight.w600,
                          color: colors.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('English · ${pack.size}', style: _small(colors)),
                    Text(pack.about, style: _small(colors)),
                  ],
                ),
              ),
              for (final voice in pack.voices)
                _VoiceRow(
                  name: voice.name,
                  selected: current == VoiceChoice(pack, voice),
                  onChoose: ready.contains(pack)
                      ? () => settings.setVoice('${VoiceChoice(pack, voice)}')
                      : null,
                  sampling: _sample == pack.sampleOf(voice),
                  onSample: () => _toggle(pack.sampleOf(voice)),
                  sampleName: pack.voices.length == 1
                      ? pack.name
                      : '${pack.name}, ${voice.name}',
                ),
              if (voices != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                  child: switch (voices.progress[pack]) {
                    final part? => _Progress(
                      pack: pack,
                      part: part,
                      onCancel: () =>
                          ref.read(voicesProvider.notifier).cancel(pack),
                    ),
                    null when ready.contains(pack) => SheetButton(
                      label: 'Delete ${pack.name}',
                      onTap: () =>
                          ref.read(voicesProvider.notifier).delete(pack),
                    ),
                    null when _advertised == pack => Text(
                      'Getting the ad',
                      style: _small(colors),
                    ),
                    null when _asksForAd(pack) => SheetButton(
                      label: 'Watch an ad to download, ${pack.size}',
                      primary: true,
                      onTap: () => _watch(pack),
                    ),
                    null => SheetButton(
                      label: 'Download ${pack.name}, ${pack.size}',
                      primary: true,
                      onTap: () => _download(pack),
                    ),
                  },
                ),
              Semantics(
                link: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => launchUrl(
                    Uri.parse(pack.licenceUrl),
                    mode: LaunchMode.externalApplication,
                  ).ignore(),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                    child: Text(
                      'Licence: ${pack.licence}.',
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
      ],
    );
  }
}

TextStyle _small(AppColors colors) =>
    AppType.sans(size: 13, height: 1.35, color: colors.textMuted);

class _Card extends StatelessWidget {
  const _Card({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: AppColors.of(context).surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.name,
    required this.selected,
    required this.onChoose,
    this.sampling = false,
    this.onSample,
    this.sampleName = '',
  });

  final String name;
  final bool selected;

  /// Null while the voice has not been downloaded.
  final VoidCallback? onChoose;
  final bool sampling;
  final VoidCallback? onSample;
  final String sampleName;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        if (onSample != null)
          Semantics(
            button: true,
            label: '${sampling ? 'Stop' : 'Hear'} $sampleName',
            excludeSemantics: true,
            onTap: onSample,
            child: InkResponse(
              onTap: onSample,
              radius: 24,
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: PlaySign(color: colors.accent, playing: sampling),
                ),
              ),
            ),
          ),
        Expanded(
          child: Semantics(
            inMutuallyExclusiveGroup: onChoose != null,
            checked: onChoose == null ? null : selected,
            child: InkWell(
              onTap: onChoose,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: EdgeInsets.fromLTRB(
                  onSample == null ? 14 : 0,
                  8,
                  14,
                  8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: AppType.sans(
                          size: 14.5,
                          color: selected ? colors.accent : colors.text,
                        ),
                      ),
                    ),
                    if (selected)
                      StrokeIcon(StrokeIcon.check, color: colors.accent),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.pack,
    required this.part,
    required this.onCancel,
  });

  final VoicePack pack;
  final double part;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // All bytes are in; what is left is checking and unpacking them.
    final text = part >= 1
        ? 'Getting ${pack.name} ready'
        : 'Downloading, ${(part * 100).floor()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(text, style: AppType.sans(size: 13, color: colors.text)),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: part >= 1 ? null : part,
            minHeight: 3,
            color: colors.accent,
            backgroundColor: colors.track,
          ),
        ),
        SheetButton(label: 'Cancel ${pack.name}', onTap: onCancel),
      ],
    );
  }
}
