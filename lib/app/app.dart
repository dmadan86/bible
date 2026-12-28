import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../device/notifications.dart';
import '../reader/reader_controller.dart';
import '../settings/settings.dart';
import '../shell/destination.dart';
import '../theme/app_theme.dart';
import '../theme/glide.dart';
import 'app_info.dart';
import 'router.dart';

/// Light icons on black system bars, in light and dark system themes alike.
const systemBars = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Color(0xFF000000),
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// Opens the verse of a reminder that was tapped.
final _reminderOpener = Provider<void>((ref) {
  final opened = ref.watch(notificationsProvider).opened.listen((verse) {
    ref.read(readerProvider.notifier).goTo(verse);
    ref.read(routerProvider).go(Destination.read.path);
  });
  ref.onDispose(opened.cancel);
});

class BibleApp extends ConsumerWidget {
  const BibleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_reminderOpener);
    return MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(
        ref.watch(settingsProvider.select((s) => s.accent)).colors,
      ),
      scrollBehavior: const GlideScrollBehavior(),
      routerConfig: ref.watch(routerProvider),
      // Without this, Android draws a light button bar under the black app.
      builder: (context, child) =>
          AnnotatedRegion(value: systemBars, child: child!),
    );
  }
}
