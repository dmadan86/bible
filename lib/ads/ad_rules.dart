import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings.dart';
import '../voices/voice_pack.dart';
import 'ad_source.dart';

/// Decides when an ad may be shown. Readers should hardly notice them.
class AdRules {
  AdRules(this._read, this._write, {required this.now});

  /// A new reader sees none for this long. A test build can shorten it.
  static const quietDays = int.fromEnvironment('AD_FREE_DAYS', defaultValue: 3);
  static const perDay = 2;
  static const pause = Duration(hours: 4);

  static const _firstKey = 'first_opened';
  static const _seenKey = 'ads_seen';
  static const _unlockedKey = 'unlocked_voices';

  final String? Function(String key) _read;
  final void Function(String key, String value) _write;
  final DateTime Function() now;

  /// Call when the app opens, which starts the quiet days.
  void opened() {
    if (DateTime.tryParse(_read(_firstKey) ?? '') == null) {
      _write(_firstKey, now().toIso8601String());
    }
  }

  List<DateTime> get _seen => [
    for (final time in (_read(_seenKey) ?? '').split(','))
      ?DateTime.tryParse(time),
  ];

  /// Whether the card on Home may be there now.
  bool get cardIsDue {
    final time = now();
    final first = DateTime.tryParse(_read(_firstKey) ?? '');
    if (first == null) return false;
    if (time.difference(first) < const Duration(days: quietDays)) return false;
    final today = _seen.where(
      (seen) =>
          seen.year == time.year &&
          seen.month == time.month &&
          seen.day == time.day,
    );
    return today.length < perDay &&
        _seen.every((seen) => time.difference(seen).abs() >= pause);
  }

  void cardSeen() {
    final seen = [..._seen, now()];
    final last = seen.length > perDay
        ? seen.sublist(seen.length - perDay)
        : seen;
    _write(_seenKey, last.map((time) => time.toIso8601String()).join(','));
  }

  Set<String> get _unlocked => {...(_read(_unlockedKey) ?? '').split(',')};

  /// Whether an ad has to be watched before [pack] can be downloaded. Once is
  /// enough, also when it is deleted and downloaded again.
  bool asksForAd(VoicePack pack) =>
      pack.forAnAd && !_unlocked.contains(pack.id);

  void unlock(VoicePack pack) =>
      _write(_unlockedKey, ({..._unlocked, pack.id}..remove('')).join(','));
}

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final adRulesProvider = Provider<AdRules>((ref) {
  final store = ref.watch(preferenceStoreProvider);
  return AdRules(store.read, store.write, now: ref.watch(clockProvider));
});

/// Whether the settings have to offer the choices about ads.
final adPrivacyChoicesProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(adSourceProvider).hasPrivacyChoices(),
);
