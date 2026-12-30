import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../content/content.dart';
import '../content/content_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'ad_rules.dart';
import 'ad_source.dart';

/// The one ad of the app that comes by itself. It is the last thing on Home, so
/// nothing moves when it arrives, and it is gone on the next visit.
class HomeAd extends ConsumerStatefulWidget {
  const HomeAd({super.key});

  @override
  ConsumerState<HomeAd> createState() => _HomeAdState();
}

class _HomeAdState extends ConsumerState<HomeAd> {
  /// What Google asks for its small layout.
  static const _minWidth = 320.0;
  static const _maxWidth = 400.0;
  static const _height = 92.0;

  CardAd? _ad;
  bool _loading = false;
  bool _seen = false;
  bool _inFront = false;
  ScrollPosition? _scroll;

  /// How far below the screen an ad begins to load.
  static const _ahead = 900.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_loadIfNear);
      _scroll = scroll?..addListener(_loadIfNear);
    }
    // Tabs that are not in front stay alive with their animations off.
    _inFront = TickerMode.valuesOf(context).enabled;
    if (_inFront) {
      // The length of the page is known after it was laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadIfNear());
    } else if (_seen) {
      _ad?.dispose();
      _ad = null;
      _seen = false;
    }
  }

  /// An ad takes some 45 MB of memory, so it waits until the reader comes
  /// close to the end of the page.
  void _loadIfNear() {
    if (!mounted || !_inFront || _loading || _ad != null) return;
    final scroll = _scroll;
    // While Home is still filling up, its end is near without any scrolling.
    if (scroll == null ||
        !scroll.hasContentDimensions ||
        scroll.pixels <= 0 ||
        scroll.extentAfter > _ahead) {
      return;
    }
    _load().ignore();
  }

  Future<void> _load() async {
    final source = ref.read(adSourceProvider);
    final rules = ref.read(adRulesProvider);
    if (!source.available || !rules.cardIsDue) return;
    if (ref.read(offProvider).contains(Feature.ads)) return;
    if (MediaQuery.sizeOf(context).width < _minWidth) return;
    _loading = true;
    try {
      final ad = await source.loadCard(
        AppColors.of(context),
        onSeen: () {
          if (_seen) return;
          _seen = true;
          rules.cardSeen();
        },
      );
      if (!mounted) {
        ad?.dispose();
      } else if (ad != null) {
        setState(() => _ad = ad);
      }
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _scroll?.removeListener(_loadIfNear);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        // The margins of the page give way on a narrow phone.
        final width = min(_maxWidth, max(_minWidth, constraints.maxWidth - 40));
        return Align(
          alignment: constraints.maxWidth - width < 40
              ? Alignment.center
              : Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(
              top: 30,
              left: constraints.maxWidth - width < 40 ? 0 : 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  'Advertisement',
                  style: AppType.sans(
                    size: 12,
                    color: AppColors.of(context).textMuted,
                  ),
                ),
                SizedBox(
                  width: width,
                  height: _height,
                  child: ad.build(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
