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

  /// The voice that was asked for, of each pack that is on its way.
  final _wanted = <VoicePack, PackVoiceInfo>{};
  bool _licences = false;

  Future<void> _watch(VoicePack pack, PackVoiceInfo voice) async {
    if (_advertised != null) return;
    final tell = appMessenger(context);
    final source = ref.read(adSourceProvider);
    final rules = ref.read(adRulesProvider);
    setState(() {
      _advertised = pack;
      _wanted[pack] = voice;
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
        await _download(pack, voice);
      case RewardResult.closed:
        tell('Watch the ad to the end to download ${voice.name}.');
      case RewardResult.unavailable:
        // Not the reader's fault, so it does not cost them the voice.
        tell('There is no ad right now, so ${voice.name} is free this time.');
        await _download(pack, voice);
    }
  }

  Future<void> _download(VoicePack pack, PackVoiceInfo voice) async {
    final tell = appMessenger(context);
    final settings = ref.read(settingsProvider.notifier);
    final chosen = ref.read(settingsProvider).voice;
    setState(() => _wanted[pack] = voice);
    if (!await ref.read(voicesProvider.notifier).download(pack)) {
      return tell('${voice.name} could not be downloaded. Try again later.');
    }
    // Who asks for a voice wants to hear it, unless another was chosen
    // meanwhile.
    if (mounted && ref.read(settingsProvider).voice == chosen) {
      settings.setVoice('${VoiceChoice(pack, voice)}');
    }
  }

  /// What stands at the end of the row of a voice that is not here yet.
  Widget? _action(VoicePack pack, PackVoiceInfo voice, VoicesState voices) {
    if (voices.ready.contains(pack)) return null;
    if (voices.progress.containsKey(pack) || _advertised == pack) {
      // The other voices of the pack arrive with this one.
      if ((_wanted[pack] ?? pack.voices.first) != voice) return null;
      if (_advertised == pack) return null;
      return _TextAction(
        label: 'Cancel',
        spoken: 'Cancel ${voice.name}',
        onTap: () => ref.read(voicesProvider.notifier).cancel(pack),
      );
    }
    final ad = _asksForAd(pack);
    final colors = AppColors.of(context);
    void start() => ad ? _watch(pack, voice) : _download(pack, voice);
    return Semantics(
      button: true,
      label:
          '${ad ? 'Watch an ad to download' : 'Download'} ${voice.name}, '
          '${pack.size}',
      excludeSemantics: true,
      onTap: start,
      child: InkResponse(
        onTap: start,
        radius: 24,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: StrokeIcon(StrokeIcon.backup, color: colors.accent),
          ),
        ),
      ),
    );
  }

  String _detail(VoicePack pack, PackVoiceInfo voice, VoicesState? voices) {
    final kind = voice.female ? 'Female' : 'Male';
    if (voices == null || voices.ready.contains(pack)) return kind;
    if ((_wanted[pack] ?? pack.voices.first) == voice) {
      if (_advertised == pack) return 'Getting the ad';
      // All bytes are in; what is left is checking and unpacking them.
      if (voices.progress[pack] case final part?) {
        return part >= 1
            ? 'Almost ready'
            : 'Downloading, ${(part * 100).floor()}%';
      }
    }
    return '$kind · ${pack.size}${_asksForAd(pack) ? ' · after an ad' : ''}';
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
          'connection.',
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
            for (final pack in VoicePack.all)
              for (final voice in pack.voices)
                _VoiceRow(
                  key: ValueKey(pack.sampleOf(voice)),
                  name: voice.name,
                  detail: _detail(pack, voice, voices),
                  selected: current == VoiceChoice(pack, voice),
                  onChoose: ready.contains(pack)
                      ? () => settings.setVoice('${VoiceChoice(pack, voice)}')
                      : null,
                  sampling: _sample == pack.sampleOf(voice),
                  onSample: () => _toggle(pack.sampleOf(voice)),
                  action: voices == null ? null : _action(pack, voice, voices),
                ),
          ],
        ),
        if (ready.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
              child: Text(
                'On this device',
                style: AppType.sans(
                  size: 16,
                  weight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
          ),
          _Card(
            children: [
              for (final pack in VoicePack.all)
                if (ready.contains(pack))
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 0, 8),
                          child: _Lines(name: pack.name, detail: pack.size),
                        ),
                      ),
                      _TextAction(
                        label: 'Delete',
                        spoken: 'Delete ${pack.name}',
                        onTap: () =>
                            ref.read(voicesProvider.notifier).delete(pack),
                      ),
                    ],
                  ),
            ],
          ),
        ],
        SheetButton(
          label: _licences ? 'Hide licences' : 'Licences',
          onTap: () => setState(() => _licences = !_licences),
        ),
        if (_licences)
          for (final pack in VoicePack.all)
            Semantics(
              link: true,
              child: InkWell(
                onTap: () => launchUrl(
                  Uri.parse(pack.licenceUrl),
                  mode: LaunchMode.externalApplication,
                ).ignore(),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    '${pack.name}: ${pack.licence}.',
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
    );
  }
}

TextStyle _small(AppColors colors) =>
    AppType.sans(size: 13, height: 1.35, color: colors.textMuted);

class _Card extends StatelessWidget {
  const _Card({required this.children});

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
    this.detail,
    this.sampling = false,
    this.onSample,
    this.action,
    super.key,
  });

  final String name;
  final String? detail;
  final bool selected;

  /// Null while the voice has not been downloaded.
  final VoidCallback? onChoose;
  final bool sampling;
  final VoidCallback? onSample;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        if (onSample != null)
          Semantics(
            button: true,
            label: '${sampling ? 'Stop' : 'Hear'} $name',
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
                      child: _Lines(
                        name: name,
                        detail: detail,
                        color: selected ? colors.accent : colors.text,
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
        ?action,
      ],
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.name, this.detail, this.color});

  final String name;
  final String? detail;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: AppType.sans(size: 14.5, color: color ?? colors.text),
        ),
        if (detail case final detail?) Text(detail, style: _small(colors)),
      ],
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({
    required this.label,
    required this.spoken,
    required this.onTap,
  });

  final String label;
  final String spoken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: spoken,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text(
          label,
          style: AppType.sans(
            size: 14,
            weight: FontWeight.w600,
            color: AppColors.of(context).accent,
          ),
        ),
      ),
    ),
  );
}
