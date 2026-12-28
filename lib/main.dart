import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/font_licences.dart';
import 'device/frame_log.dart';
import 'settings/preference_store.dart';
import 'settings/settings.dart';
import 'user/user_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicences();
  final preferences = await DevicePreferenceStore.open();
  final support = await getApplicationSupportDirectory();
  final userDatabase = UserDatabase.open(p.join(support.path, 'user.sqlite'));
  FrameLog.start();
  runApp(
    ProviderScope(
      overrides: [
        preferenceStoreProvider.overrideWithValue(preferences),
        userDatabaseProvider.overrideWithValue(userDatabase),
      ],
      child: const BibleApp(),
    ),
  );
}
