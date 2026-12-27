import 'dart:io';

import 'package:bible_app/app/app.dart';
import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/bible_providers.dart';
import 'package:bible_app/bible/bible_store.dart';
import 'package:bible_app/settings/preference_store.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  Future<BibleDatabase> open(Translation translation) =>
      Future.value(BibleDatabase.open('assets/bible/${translation.id}.sqlite'));
}

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
  Map<String, String> preferences = const {},
  BibleStore store = const ProjectBibleStore(),
}) async {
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
      ],
      child: const BibleApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BibleApp)));
}
