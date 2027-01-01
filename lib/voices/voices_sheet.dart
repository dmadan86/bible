import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads/ad_rules.dart';
import '../ads/ad_source.dart';
import '../content/content.dart';
import '../content/content_providers.dart';
import '../settings/settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/app_message.dart';
import '../widgets/app_sheet.dart';
import '../widgets/play_sign.dart';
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
      !ref.read(offProvider).contains(Feature.ads) &&
      ref.read(adRulesProvider).asksForAd(pack);

  /// The packs whose voices are listed.
  final _open = <VoicePack>{};
  bool _licences = false;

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
    if (!mounted) return;
    if (pack.voices.length > 1) {
      setState(() => _open.add(pack));
    } else if (ref.read(settingsProvider).voice == chosen) {
      // One voice needs no choosing, unless another was chosen meanwhile.
      settings.setVoice('${VoiceChoice(pack, pack.voices.single)}');
    }
  }

  void _toggleOpen(VoicePack pack) => setState(
    () => _open.contains(pack) ? _open.remove(pack) : _open.add(pack),
  );

  static void _openLicence(VoicePack pack) => launchUrl(
    Uri.parse(pack.licenceUrl),
    mode: LaunchMode.externalApplication,
  ).ignore();

  String _detail(VoicePack pack, VoicesState? voices, VoiceChoice? current) {
    if (_advertised == pack) return 'Getting the ad';
    if (voices?.progress[pack] case final part?) {
      // All bytes are in; what is left is checking and unpacking them.
      return part >= 1
          ? 'Almost ready'
          : 'Downloading, ${(part * 100).floor()}%';
    }
    final what = current?.pack == pack && pack.voices.length > 1
        ? current!.voice.name
        : pack.voices.length > 1
        ? '${pack.voices.length} voices'
        : pack.voices.single.kind;
    final ad =
        voices != null && !voices.ready.contains(pack) && _asksForAd(pack)
        ? ' · after an ad'
        : '';
    return '$what · ${pack.size}$ad';
  }

  /// The download, its end, or what can be done with a pack that is here.
  Widget? _action(VoicePack pack, VoicesState? voices) {
    if (voices == null || _advertised == pack) return null;
    final colors = AppColors.of(context);
    if (voices.ready.contains(pack)) {
      return PopupMenuButton<VoidCallback>(
        tooltip: 'More about ${pack.name}',
        color: colors.surface,
        icon: StrokeIcon(StrokeIcon.more, color: colors.textDim, size: 22),
        onSelected: (act) => act(),
        itemBuilder: (_) => [
          for (final (label, act) in [
            ('Licence', () => _openLicence(pack)),
            (
              'Delete ${pack.name}',
              () => ref.read(voicesProvider.notifier).delete(pack),
            ),
          ])
            PopupMenuItem(
              value: act,
              child: Text(
                label,
                style: AppType.sans(size: 14.5, color: colors.text),
              ),
            ),
        ],
      );
    }
    if (voices.progress.containsKey(pack)) {
      return _IconAction(
        icon: StrokeIcon.close,
        label: 'Cancel ${pack.name}',
        color: colors.textDim,
        onTap: () => ref.read(voicesProvider.notifier).cancel(pack),
      );
    }
    final ad = _asksForAd(pack);
    return _IconAction(
      icon: StrokeIcon.backup,
      label:
          '${ad ? 'Watch an ad to download' : 'Download'} ${pack.name}, '
          '${pack.size}',
      color: colors.accent,
      onTap: () => ad ? _watch(pack) : _download(pack),
    );
  }

  Iterable<Widget> _pack(
    VoicePack pack,
    VoicesState? voices,
    VoiceChoice? current,
  ) sync* {
    final colors = AppColors.of(context);
    final settings = ref.read(settingsProvider.notifier);
    final here = voices?.ready.contains(pack) ?? false;
    final several = pack.voices.length > 1;
    final open = _open.contains(pack);
    final selected = current?.pack == pack;
    final sample = pack.sampleOf(selected ? current!.voice : pack.voices.first);
    yield _VoiceRow(
      key: ValueKey(pack.id),
      name: pack.name,
      detail: _detail(pack, voices, current),
      highlighted: selected,
      selected: several ? null : selected,
      open: several ? open : null,
      onTap: several
          ? () => _toggleOpen(pack)
          : here
          ? () => settings.setVoice('${VoiceChoice(pack, pack.voices.single)}')
          : null,
      leading: _PlayButton(
        name: pack.name,
        playing: _sample == sample && !open,
        filled: selected,
        onTap: () => _toggle(sample),
      ),
      trailing: [
        if (several)
          StrokeIcon(
            open ? StrokeIcon.up : StrokeIcon.down,
            color: colors.textDim,
            size: 20,
          )
        else if (selected)
          StrokeIcon(StrokeIcon.check, color: colors.accent, size: 22),
      ],
      action: _action(pack, voices),
      progress: voices?.progress[pack],
    );
    if (!several || !open) return;
    yield Container(
      key: ValueKey('${pack.id} voices'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          for (final voice in pack.voices)
            _VoiceRow(
              name: voice.name,
              detail: voice.kind,
              inOneLine: true,
              selected: here ? current == VoiceChoice(pack, voice) : null,
              onTap: here
                  ? () => settings.setVoice('${VoiceChoice(pack, voice)}')
                  : null,
              leading: _PlayButton(
                name: several ? '${pack.name}, ${voice.name}' : voice.name,
                playing: _sample == pack.sampleOf(voice),
                onTap: () => _toggle(pack.sampleOf(voice)),
              ),
              trailing: [
                if (_sample == pack.sampleOf(voice)) const _SoundWave(),
                if (here) _Radio(on: current == VoiceChoice(pack, voice)),
              ],
              last: voice == pack.voices.last,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final voices = ref.watch(voicesProvider).value;
    final chosen = VoiceChoice.parse(
      ref.watch(settingsProvider.select((s) => s.voice)),
    );
    final settings = ref.read(settingsProvider.notifier);
    final ready = voices?.ready ?? const <VoicePack>{};
    final current = ready.contains(chosen?.pack) ? chosen : null;
    final others = VoicePack.all.where((pack) => !ready.contains(pack));
    return ListView(
      padding: EdgeInsets.fromLTRB(
        10,
        0,
        10,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Choose a voice',
                        style: AppType.serif(
                          size: 27,
                          weight: FontWeight.w500,
                          color: colors.text,
                        ),
                      ),
                    ),
                    Text(
                      'Tap play to hear a sample. Downloads work offline.',
                      style: _small(colors),
                    ),
                  ],
                ),
              ),
              _IconAction(
                icon: StrokeIcon.close,
                label: 'Close',
                color: colors.text,
                size: 22,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _VoiceRow(
          name: 'Device voice',
          selected: current == null,
          onTap: () => settings.setVoice(null),
          leading: SizedBox.square(
            dimension: 48,
            child: Center(
              child: StrokeIcon(
                StrokeIcon.device,
                color: colors.textDim,
                size: 26,
              ),
            ),
          ),
          trailing: [_Radio(on: current == null)],
        ),
        if (ready.isNotEmpty) ...[
          const _Heading('Downloaded'),
          for (final pack in VoicePack.all)
            if (ready.contains(pack)) ..._pack(pack, voices, current),
        ],
        if (others.isNotEmpty) ...[
          const _Heading('Available to download'),
          for (final pack in others) ..._pack(pack, voices, current),
        ],
        const SizedBox(height: 12),
        Semantics(
          button: true,
          expanded: _licences,
          child: InkWell(
            onTap: () => setState(() => _licences = !_licences),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text('Licences of the voices', style: _small(colors)),
            ),
          ),
        ),
        if (_licences)
          for (final pack in VoicePack.all)
            Semantics(
              link: true,
              child: InkWell(
                onTap: () => _openLicence(pack),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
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
    AppType.sans(size: 13.5, height: 1.35, color: colors.textMuted);

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 20, 14, 8),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        semanticsLabel: text,
        style: AppType.sans(
          size: 12,
          weight: FontWeight.w600,
          letterSpacing: 12 * 0.12,
          color: AppColors.of(context).textMuted,
        ),
      ),
    ),
  );
}

/// A voice or a pack of them: a sample on the left, then what it is, then
/// what can be done with it.
class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.name,
    required this.onTap,
    required this.leading,
    this.detail,
    this.inOneLine = false,
    this.selected,
    this.highlighted = false,
    this.open,
    this.trailing = const [],
    this.action,
    this.progress,
    this.last = false,
    super.key,
  });

  final String name;
  final String? detail;
  final bool inOneLine;

  /// Null for what cannot be chosen, now or ever.
  final bool? selected;
  final bool highlighted;

  /// Null where there is nothing to open.
  final bool? open;
  final VoidCallback? onTap;
  final Widget leading;
  final List<Widget> trailing;
  final Widget? action;

  /// How much of it has been downloaded, from 0 to 1.
  final double? progress;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final texts = [
      Text(name, style: AppType.sans(size: 16, color: colors.text)),
      if (detail case final detail?) Text(detail, style: _small(colors)),
    ];
    return Material(
      color: highlighted ? colors.accentTint : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 6),
              leading,
              Expanded(
                child: Semantics(
                  container: true,
                  button: open != null,
                  expanded: open,
                  inMutuallyExclusiveGroup: onTap != null && selected != null,
                  checked: onTap == null ? null : selected,
                  child: InkWell(
                    onTap: onTap,
                    child: Container(
                      constraints: BoxConstraints(
                        minHeight: inOneLine ? 48 : 56,
                      ),
                      padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
                      child: Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: inOneLine
                                ? Wrap(
                                    spacing: 16,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: texts,
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: texts,
                                  ),
                          ),
                          ...trailing,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              ?action,
            ],
          ),
          if (progress case final part?)
            LinearProgressIndicator(
              value: part >= 1 ? null : part,
              minHeight: 2,
              color: colors.accent,
              backgroundColor: colors.track,
            )
          else if (!last && !highlighted)
            Divider(
              height: 1,
              thickness: 1,
              indent: 10,
              endIndent: 10,
              color: colors.hairline,
            ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.name,
    required this.playing,
    required this.onTap,
    this.filled = false,
  });

  final String name;
  final bool playing;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final full = playing || filled;
    return Semantics(
      container: true,
      button: true,
      label: '${playing ? 'Stop' : 'Hear'} $name',
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: full ? colors.accent : null,
                border: full
                    ? null
                    : Border.all(color: colors.text, width: 1.5),
              ),
              child: SizedBox.square(
                dimension: 12,
                child: FittedBox(
                  child: PlaySign(
                    color: full ? colors.onAccent : colors.text,
                    playing: playing,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.size = 20,
  });

  final String icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: StrokeIcon(icon, color: color, size: size),
        ),
      ),
    ),
  );
}

class _Radio extends StatelessWidget {
  const _Radio({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: 18,
      height: 18,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: on ? colors.accent : colors.textMuted,
          width: 1.5,
        ),
      ),
      child: on
          ? DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent,
              ),
            )
          : null,
    );
  }
}

/// Moves while a sample is heard, except for those who want no motion.
class _SoundWave extends StatefulWidget {
  const _SoundWave();

  @override
  State<_SoundWave> createState() => _SoundWaveState();
}

class _SoundWaveState extends State<_SoundWave>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _time.stop();
    } else if (!_time.isAnimating) {
      _time.repeat();
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size(72, 22),
      painter: _WavePainter(_time, AppColors.of(context).accent),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.time, this.color) : super(repaint: time);

  final Animation<double> time;
  final Color color;

  static const _bars = [2, 2, 2, 4, 7, 12, 20, 13, 9, 9, 5, 2, 2, 2];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final step = size.width / _bars.length;
    for (final (i, bar) in _bars.indexed) {
      final beat = 0.75 + 0.25 * math.cos(2 * math.pi * (time.value - i / 5));
      final half = math.max(0, bar * beat / 2 - 1);
      final x = step * (i + 0.5);
      canvas.drawLine(
        Offset(x, size.height / 2 - half),
        Offset(x, size.height / 2 + half),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}
