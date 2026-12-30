import 'app_colors.dart';

enum AccentTheme {
  amber('Amber', AppColors.amber, AppColors.amberDay),
  green('Green', AppColors.green, AppColors.greenDay);

  const AccentTheme(this.label, this.night, this.day);

  final String label;
  final AppColors night;
  final AppColors day;
}
