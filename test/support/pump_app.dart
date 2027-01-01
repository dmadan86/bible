import 'dart:io';

import 'package:bible_app/ads/ad_rules.dart';
import 'package:bible_app/ads/ad_source.dart';
import 'package:bible_app/app/app.dart';
import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/bible_providers.dart';
import 'package:bible_app/bible/bible_store.dart';
import 'package:bible_app/device/backup_files.dart';
import 'package:bible_app/device/calendar.dart';
import 'package:bible_app/device/daily_widget.dart';
import 'package:bible_app/device/notifications.dart';
import 'package:bible_app/device/now_playing.dart';
import 'package:bible_app/device/sharing.dart';
import 'package:bible_app/device/voice.dart';
import 'package:bible_app/links/link_database.dart';
import 'package:bible_app/search/search_screen.dart';
import 'package:bible_app/settings/preference_store.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:bible_app/voices/clip_player.dart';
import 'package:bible_app/voices/voice_files.dart';
import 'package:bible_app/voices/voices.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_device.dart';

const phone = Size(390, 844);
const tablet = Size(1024, 768);
const desktop = Size(1440, 900);

/// Opens the real databases straight from the project folder.
class ProjectBibleStore implements BibleStore {
  const ProjectBibleStore();

  @override
  Future<List<Translation>> translations() => Future.value(
    Translation.listFromManifest(
      File('assets/bible/manifest.json').readAsStringSync(),
    ),
  );

  @override
  Future<List<Translation>> catalogue() async => const [];

  @override
  Future<BibleDatabase> open(Translation translation) =>
      Future.value(BibleDatabase.open('assets/bible/${translation.id}.sqlite'));

  @override
  Future<LinkDatabase> openLinks() =>
      Future.value(LinkDatabase.open('assets/links/links.sqlite'));
}

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
  Map<String, String> preferences = const {},
  BibleStore store = const ProjectBibleStore(),
  UserDatabase? user,
  FakeDevice? device,
  Voice Function(Ref)? voice,
  List<Override> overrides = const [],
}) async {
  device ??= FakeDevice();
  // Assets cached by an earlier test never finish loading in this one.
  rootBundle.clear();
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        preferenceStoreProvider.overrideWithValue(
          MemoryPreferenceStore(preferences),
        ),
        bibleStoreProvider.overrideWithValue(store),
        // An isolate never answers within the made-up time of a test.
        searcherProvider.overrideWithValue((path, words) async {
          final bible = BibleDatabase.open(path);
          final found = bible.search(words);
          bible.close();
          return found;
        }),
        notificationsProvider.overrideWithValue(device),
        calendarProvider.overrideWithValue(device),
        dailyWidgetProvider.overrideWithValue(device.widget),
        sharingProvider.overrideWithValue(device),
        backupFilesProvider.overrideWithValue(device),
        adSourceProvider.overrideWithValue(device.ads),
        clockProvider.overrideWithValue(() => device!.time),
        nowPlayingProvider.overrideWithValue(device.player),
        voiceProvider.overrideWith(voice ?? (_) => device!),
        clipPlayerProvider.overrideWithValue(device.clips),
        voiceFilesProvider.overrideWithValue(device.packs),
        if (user != null) userDatabaseProvider.overrideWithValue(user),
        ...overrides,
      ],
      child: const BibleApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BibleApp)));
}
