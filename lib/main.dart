import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'ads/ad_rules.dart';
import 'app/app.dart';
import 'app/asset_licences.dart';
import 'app/opening.dart';
import 'device/crash_reports.dart';
import 'settings/preference_store.dart';
import 'settings/settings.dart';
import 'user/user_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAssetLicences();
  final preferences = await DevicePreferenceStore.open();
  final support = await getApplicationSupportDirectory();
  final userDatabase = UserDatabase.open(p.join(support.path, 'user.sqlite'));
  final container = ProviderContainer(
    overrides: [
      preferenceStoreProvider.overrideWithValue(preferences),
      userDatabaseProvider.overrideWithValue(userDatabase),
    ],
  );
  container.read(adRulesProvider).opened();
  // Not waited for: the app must open even when this can't.
  container.read(crashReportsProvider.notifier).resume().ignore();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const Opening(child: BibleApp()),
    ),
  );
}
