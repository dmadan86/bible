import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../theme/app_colors.dart';

/// Which ads this build asks for. Without both of these it has no ads at all,
/// so that nobody is ever shown a test ad by mistake.
const _cardUnit = String.fromEnvironment('AD_CARD_UNIT');
const _rewardedUnit = String.fromEnvironment('AD_REWARDED_UNIT');

/// Asks for Google's test ads, which may be tapped freely. Tapping one's own
/// real ads can end an account.
const _testAds = bool.fromEnvironment('TEST_ADS');

enum RewardResult {
  /// Watched to the end.
  earned,

  /// Closed before the end.
  closed,

  /// There was no ad to show.
  unavailable,
}

/// An ad that is ready to be shown. Whoever asked for it disposes it.
abstract interface class CardAd {
  Widget build(BuildContext context);
  void dispose();
}

/// Where ads come from.
abstract interface class AdSource {
  /// False where a build has no ads. Google serves them to phones and tablets
  /// only.
  bool get available;

  /// Null when there is none. [onSeen] is called once it is on the screen.
  Future<CardAd?> loadCard(AppColors colors, {required VoidCallback onSeen});

  /// Fills the screen until the reader closes it.
  Future<RewardResult> showRewarded();

  /// Whether the law where the reader lives lets them change their choices.
  Future<bool> hasPrivacyChoices();

  Future<void> showPrivacyChoices();
}

class GoogleAds implements AdSource {
  /// Not based on what someone did before, which here could tell their faith.
  static const _request = AdRequest(nonPersonalizedAds: true);
  static const _patience = Duration(seconds: 15);

  @override
  bool get available =>
      (Platform.isAndroid || Platform.isIOS) &&
      (_testAds || _cardUnit.isNotEmpty && _rewardedUnit.isNotEmpty);

  String _unit(String own, {required String android, required String ios}) =>
      !_testAds
      ? own
      : 'ca-app-pub-3940256099942544/${Platform.isAndroid ? android : ios}';

  Future<bool>? _starting;

  /// Asks for consent where that is needed, before anything else happens.
  Future<bool> _start() async {
    try {
      if (await (_starting ??= _begin())) return true;
    } on Object {
      // The same as no: there are no ads then.
    }
    // Asked again next time, as there may have been no connection.
    _starting = null;
    return false;
  }

  Future<bool> _begin() async {
    final asked = Completer<void>();
    void done(Object? _) {
      if (!asked.isCompleted) asked.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(done),
      done,
    );
    await asked.future;
    if (!await ConsentInformation.instance.canRequestAds()) return false;
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
    );
    await MobileAds.instance.initialize();
    return true;
  }

  @override
  Future<CardAd?> loadCard(
    AppColors colors, {
    required VoidCallback onSeen,
  }) async {
    if (!await _start()) return null;
    final loaded = Completer<CardAd?>();
    NativeTemplateTextStyle text(Color color, {Color? on}) =>
        NativeTemplateTextStyle(textColor: color, backgroundColor: on);
    final ad = NativeAd(
      adUnitId: _unit(_cardUnit, android: '2247696110', ios: '3986624511'),
      request: _request,
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.small,
        mainBackgroundColor: colors.surface,
        cornerRadius: 14,
        primaryTextStyle: text(colors.text),
        secondaryTextStyle: text(colors.textMuted),
        tertiaryTextStyle: text(colors.textMuted),
        callToActionTextStyle: text(colors.onAccent, on: colors.accent),
      ),
      listener: NativeAdListener(
        onAdLoaded: (ad) => loaded.complete(_GoogleCardAd(ad as NativeAd)),
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          loaded.complete(null);
        },
        onAdImpression: (_) => onSeen(),
      ),
    );
    await ad.load();
    return loaded.future;
  }

  @override
  Future<RewardResult> showRewarded() async {
    if (!await _start()) return RewardResult.unavailable;
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: _unit(_rewardedUnit, android: '5224354917', ios: '1712485313'),
      request: _request,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          // Nobody is waiting any more.
          if (loaded.isCompleted) {
            ad.dispose();
          } else {
            loaded.complete(ad);
          }
        },
        onAdFailedToLoad: (_) {
          if (!loaded.isCompleted) loaded.complete(null);
        },
      ),
    );
    final ad = await loaded.future.timeout(
      _patience,
      onTimeout: () {
        loaded.complete(null);
        return null;
      },
    );
    if (ad == null) return RewardResult.unavailable;
    final closed = Completer<RewardResult>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) =>
          closed.complete(earned ? RewardResult.earned : RewardResult.closed),
      onAdFailedToShowFullScreenContent: (_, _) =>
          closed.complete(RewardResult.unavailable),
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    final result = await closed.future;
    await ad.dispose();
    return result;
  }

  @override
  Future<bool> hasPrivacyChoices() async =>
      available &&
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;

  @override
  Future<void> showPrivacyChoices() => ConsentForm.showPrivacyOptionsForm((_) {
    // Closed, or could not be opened. Neither changes anything here.
  });
}

class _GoogleCardAd implements CardAd {
  const _GoogleCardAd(this._ad);

  final NativeAd _ad;

  @override
  Widget build(BuildContext context) => AdWidget(ad: _ad);

  @override
  void dispose() => _ad.dispose();
}

final adSourceProvider = Provider<AdSource>((ref) => GoogleAds());
