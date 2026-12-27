import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/font_licences.dart';
import 'settings/preference_store.dart';
import 'settings/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicences();
  final preferences = await DevicePreferenceStore.open();
  runApp(
    ProviderScope(
      overrides: [preferenceStoreProvider.overrideWithValue(preferences)],
      child: const BibleApp(),
    ),
  );
}
