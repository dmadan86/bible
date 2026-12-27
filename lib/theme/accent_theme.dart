import 'app_colors.dart';

enum AccentTheme {
  amber('Amber', AppColors.amber),
  green('Green', AppColors.green);

  const AccentTheme(this.label, this.colors);

  final String label;
  final AppColors colors;
}
