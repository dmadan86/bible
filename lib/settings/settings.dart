import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../theme/accent_theme.dart';
import 'preference_store.dart';

/// How the reader moves from one chapter to the next.
enum ReadingMode {
  scroll('Scroll', 'One long page. Keep scrolling into the next chapter.'),
  swipe('Swipe', 'One chapter at a time. Swipe sideways to turn.');

  const ReadingMode(this.label, this.description);

  final String label;
  final String description;
}

/// How the list of marked verses is sorted.
/// The night look is the design. Day is ink on paper.
enum Look {
  night('Night', ThemeMode.dark),
  day('Day', ThemeMode.light),
  device('Same as device', ThemeMode.system);

  const Look(this.label, this.mode);

  final String label;
  final ThemeMode mode;
}

enum MineOrder {
  newest('Newest first'),
  oldest('Oldest first'),
  bible('Order of the Bible');

  const MineOrder(this.label);

  final String label;
}

@immutable
class Settings {
  const Settings({
    this.accent = AccentTheme.amber,
    this.look = Look.night,
    this.readingMode = ReadingMode.scroll,
    this.textSize = 16,
    this.translationId = 'kjv',
    this.mineOrder = MineOrder.newest,
    this.listenSpeed = 1,
    this.voice,
  });

  static const minTextSize = 14;
  static const maxTextSize = 28;

  final AccentTheme accent;
  final Look look;
  final ReadingMode readingMode;

  /// Size of scripture, before the system text scale is applied.
  final int textSize;
  final String translationId;
  final MineOrder mineOrder;

  /// How fast verses are read aloud, where 1 is normal.
  final double listenSpeed;

  /// The downloaded voice that reads aloud. Null for the voice of the device.
  final String? voice;

  Settings copyWith({
    AccentTheme? accent,
    Look? look,
    ReadingMode? readingMode,
    int? textSize,
    String? translationId,
    MineOrder? mineOrder,
    double? listenSpeed,
    String? Function()? voice,
  }) {
    return Settings(
      accent: accent ?? this.accent,
      look: look ?? this.look,
      readingMode: readingMode ?? this.readingMode,
      textSize: textSize ?? this.textSize,
      translationId: translationId ?? this.translationId,
      mineOrder: mineOrder ?? this.mineOrder,
      listenSpeed: listenSpeed ?? this.listenSpeed,
      voice: voice == null ? this.voice : voice(),
    );
  }
}

/// Replaced in `main` once the store has been read from disk.
final preferenceStoreProvider = Provider<PreferenceStore>(
  (ref) => MemoryPreferenceStore(),
);

class SettingsController extends Notifier<Settings> {
  PreferenceStore get _store => ref.read(preferenceStoreProvider);

  @override
  Settings build() {
    final store = ref.watch(preferenceStoreProvider);
    const defaults = Settings();
    return Settings(
      accent:
          AccentTheme.values.asNameMap()[store.read('accent')] ??
          defaults.accent,
      look: Look.values.asNameMap()[store.read('look')] ?? defaults.look,
      readingMode:
          ReadingMode.values.asNameMap()[store.read('reading_mode')] ??
          defaults.readingMode,
      textSize:
          int.tryParse(store.read('text_size') ?? '')
              ?.clamp(Settings.minTextSize, Settings.maxTextSize) ??
          defaults.textSize,
      translationId: store.read('translation') ?? defaults.translationId,
      mineOrder:
          MineOrder.values.asNameMap()[store.read('mine_order')] ??
          defaults.mineOrder,
      listenSpeed:
          double.tryParse(store.read('listen_speed') ?? '')?.clamp(0.5, 2) ??
          defaults.listenSpeed,
      voice: store.read('voice'),
    );
  }

  void setAccent(AccentTheme accent) {
    state = state.copyWith(accent: accent);
    _store.write('accent', accent.name);
  }

  void setLook(Look look) {
    state = state.copyWith(look: look);
    _store.write('look', look.name);
  }

  void setReadingMode(ReadingMode mode) {
    state = state.copyWith(readingMode: mode);
    _store.write('reading_mode', mode.name);
  }

  void setTextSize(int size) {
    final clamped = size.clamp(Settings.minTextSize, Settings.maxTextSize);
    state = state.copyWith(textSize: clamped);
    _store.write('text_size', '$clamped');
  }

  void setTranslation(String id) {
    state = state.copyWith(translationId: id);
    _store.write('translation', id);
  }

  void setMineOrder(MineOrder order) {
    state = state.copyWith(mineOrder: order);
    _store.write('mine_order', order.name);
  }

  void setListenSpeed(double speed) {
    state = state.copyWith(listenSpeed: speed);
    _store.write('listen_speed', '$speed');
  }

  void setVoice(String? voice) {
    state = state.copyWith(voice: () => voice);
    _store.write('voice', voice ?? '');
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);
