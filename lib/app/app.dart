import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../bible/reference.dart';
import '../content/content_providers.dart';
import '../device/daily_widget.dart';
import '../device/notifications.dart';
import '../listen/mini_view.dart';
import '../listen/player_link.dart';
import '../moments/daily_notes.dart';
import '../moments/widget_verses.dart';
import '../reader/reader_controller.dart';
import '../settings/settings.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glide.dart';
import '../theme/system_bars.dart';
import 'app_info.dart';
import 'router.dart';

/// Opens the verse that was tapped in a notification or on the home screen.
final _verseOpener = Provider<void>((ref) {
  void open(Reference verse) {
    ref.read(readerProvider.notifier).goTo(verse);
    ref.read(routerProvider).go(Destination.read.path);
  }

  for (final opened in [
    ref.watch(notificationsProvider).opened,
    ref.watch(dailyWidgetProvider).opened,
  ]) {
    ref.onDispose(opened.listen(open).cancel);
  }
});

class BibleApp extends ConsumerWidget {
  const BibleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(_verseOpener)
      ..watch(playerLinkProvider)
      ..watch(contentUpdater)
      ..watch(dailyNotesPlanner)
      ..watch(widgetPlanner);
    final accent = ref.watch(settingsProvider.select((s) => s.accent));
    return MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(accent.day),
      darkTheme: buildAppTheme(accent.night),
      themeMode: ref.watch(settingsProvider.select((s) => s.look)).mode,
      scrollBehavior: const GlideScrollBehavior(),
      routerConfig: ref.watch(routerProvider),
      // Without this, Android draws a light button bar under a black app.
      builder: (context, child) => AnnotatedRegion(
        value: systemBars(AppColors.of(context)),
        child: MiniSwitch(child: child!),
      ),
    );
  }
}
