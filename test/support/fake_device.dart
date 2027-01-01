import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bible_app/ads/ad_source.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/device/backup_files.dart';
import 'package:bible_app/device/calendar.dart';
import 'package:bible_app/device/daily_widget.dart';
import 'package:bible_app/device/notifications.dart';
import 'package:bible_app/device/now_playing.dart';
import 'package:bible_app/device/sharing.dart';
import 'package:bible_app/device/voice.dart';
import 'package:bible_app/moments/daily_notes.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/user/reminder.dart';
import 'package:bible_app/voices/clip_player.dart';
import 'package:bible_app/voices/voice_files.dart';
import 'package:bible_app/voices/voice_pack.dart';
import 'package:flutter/widgets.dart';

/// Stands in for the system and records what the app asks of it.
class FakeDevice
    implements Notifications, CalendarApp, Sharing, BackupFiles, Voice {
  FakeDevice({this.allow = true, this.failing = false});

  final bool allow;
  final bool failing;

  final taps = StreamController<Reference>();
  final scheduled = <Reminder, String>{};
  final entries = <CalendarEntry>[];
  final sharedTexts = <String>[];
  final sharedImages = <String, Uint8List>{};

  /// Files saved by the app. The last one is what it opens again.
  final files = <String, Uint8List>{};

  /// What was read aloud, and at which speeds reading started.
  final spoken = <String>[];
  final speeds = <double>[];
  bool screenKeptOn = false;
  Completer<void>? _speaking;

  /// Whether the voice needs time before it is heard.
  bool slow = false;

  /// Tells how much of the verse was said.
  ValueChanged<double>? sayPart;

  /// Lets the voice come to the end of what it is saying.
  void finishSpeaking() {
    final speaking = _speaking;
    _speaking = null;
    speaking!.complete();
  }

  @override
  Future<bool> start(double speed) async {
    if (!allow) return false;
    speeds.add(speed);
    return screenKeptOn = true;
  }

  @override
  Future<void> speak(String text, {ValueChanged<double>? onPart}) {
    sayPart = onPart;
    if (failing) throw Exception('no');
    spoken.add(text);
    if (!slow) onPart?.call(0);
    return (_speaking = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    if (_speaking != null) finishSpeaking();
    screenKeptOn = false;
  }

  /// What the voice was told comes next.
  final prepared = <String>[];

  @override
  void prepare(String text, {double? speed}) => prepared.add(text);

  final player = FakePlayer();
  final clips = FakeClips();
  final ads = FakeAds();
  final widget = FakeDailyWidget();
  DateTime time = DateTime(2026, 12, 28, 9);
  final packs = FakePacks();

  @override
  Stream<Reference> get opened => taps.stream;

  @override
  Future<bool> allowed() async => allow;

  @override
  Future<void> schedule(Reminder reminder, {required String text}) async {
    if (failing) throw Exception('no');
    scheduled[reminder] = text;
  }

  @override
  Future<void> cancel(Reminder reminder) async =>
      scheduled.removeWhere((key, _) => key.id == reminder.id);

  /// The daily verses the system was last given.
  var planned = <VerseNote>[];

  @override
  Future<void> planVerses(List<VerseNote> notes) async {
    if (failing) throw Exception('no');
    planned = notes;
  }

  @override
  Future<bool> propose(CalendarEntry entry) async {
    if (failing) throw Exception('no');
    entries.add(entry);
    return true;
  }

  @override
  Future<bool> save(Uint8List bytes, {required String name}) async {
    if (failing) throw Exception('no');
    files[name] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> open() async => files.values.lastOrNull;

  @override
  Future<void> text(String text, {required Rect from}) async =>
      sharedTexts.add(text);

  @override
  Future<void> image(
    Uint8List png, {
    required String name,
    required Rect from,
  }) async => sharedImages[name] = png;
}

/// The widget on the home screen.
class FakeDailyWidget implements DailyWidget {
  final taps = StreamController<Reference>();
  var kept = <WidgetVerse>[];
  int added = 0;

  /// Not on an iPhone, where only people can put it on the home screen.
  bool addable = true;

  @override
  bool works = false;

  @override
  Future<void> keep(List<WidgetVerse> verses) async => kept = verses;

  @override
  Stream<Reference> get opened => taps.stream;

  @override
  Future<bool> canAdd() async => works && addable;

  @override
  Future<bool> add() async {
    added++;
    return true;
  }
}

/// The player of the system. Null while there is none.
class FakePlayer implements NowPlaying {
  final taps = StreamController<PlayerOrder>.broadcast();
  Playing? shown;

  @override
  Stream<PlayerOrder> get orders => taps.stream;

  @override
  Future<void> show(Playing? playing) async => shown = playing;
}

class FakeAds implements AdSource {
  @override
  bool available = false;
  bool choices = false;
  bool hasCard = true;
  RewardResult reward = RewardResult.earned;
  int rewardedShown = 0;
  int choicesShown = 0;
  final cards = <FakeCard>[];

  @override
  Future<CardAd?> loadCard(
    AppColors colors, {
    required VoidCallback onSeen,
  }) async {
    if (!hasCard) return null;
    final card = FakeCard(onSeen);
    cards.add(card);
    return card;
  }

  @override
  Future<RewardResult> showRewarded() async {
    rewardedShown++;
    return reward;
  }

  @override
  Future<bool> hasPrivacyChoices() async => choices;

  @override
  Future<void> showPrivacyChoices() async => choicesShown++;
}

class FakeCard implements CardAd {
  FakeCard(this.see);

  final VoidCallback see;
  bool disposed = false;

  @override
  Widget build(BuildContext context) => const Text('A shop');

  @override
  void dispose() => disposed = true;
}

/// Records what is played. It goes on until [finish] or [stop].
class FakeClips implements ClipPlayer {
  final played = <String>[];
  Completer<void>? _playing;

  void finish() {
    final playing = _playing;
    _playing = null;
    playing?.complete();
  }

  @override
  Future<void> playAsset(String name) => playFile(name);

  @override
  Future<void> playFile(String path, {VoidCallback? onStart}) {
    finish();
    played.add(path);
    onStart?.call();
    return (_playing = Completer<void>()).future;
  }

  @override
  Future<void> stop() async => finish();
}

/// Packs that arrive as far as the test sends them.
class FakePacks implements VoiceFiles {
  final present = <VoicePack>{};
  final arriving = <VoicePack, StreamController<double>>{};
  final cancelled = <VoicePack>[];

  @override
  Future<Set<VoicePack>> installed() async => {...present};

  @override
  Future<Directory> folderOf(VoicePack pack) async => Directory(pack.id);

  @override
  Stream<double> download(VoicePack pack) =>
      (arriving[pack] = StreamController<double>(
        onCancel: () => cancelled.add(pack),
      )).stream;

  @override
  Future<void> delete(VoicePack pack) async => present.remove(pack);
}
