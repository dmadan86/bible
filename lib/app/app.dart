import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/settings.dart';
import '../theme/app_theme.dart';
import 'app_info.dart';
import 'router.dart';

class BibleApp extends ConsumerWidget {
  const BibleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(
        ref.watch(settingsProvider.select((s) => s.accent)).colors,
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
