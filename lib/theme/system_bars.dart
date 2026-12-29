import 'package:flutter/services.dart';

import 'app_colors.dart';

/// System bars that belong to the app, whatever theme the system has.
SystemUiOverlayStyle systemBars(AppColors colors) => SystemUiOverlayStyle(
  statusBarColor: const Color(0x00000000),
  statusBarIconBrightness: colors.isDay ? Brightness.dark : Brightness.light,
  statusBarBrightness: colors.brightness,
  systemNavigationBarColor: colors.isDay
      ? colors.background
      : const Color(0xFF000000),
  systemNavigationBarIconBrightness: colors.isDay
      ? Brightness.dark
      : Brightness.light,
  systemNavigationBarContrastEnforced: false,
);
