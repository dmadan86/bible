import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/stroke_icon.dart';
import 'account.dart';

/// The first letter of whoever is signed in, or the outline of a person.
class AccountAvatar extends StatelessWidget {
  const AccountAvatar(this.account, {this.size = 64, super.key});

  final Account? account;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final name = account?.title ?? '';
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: name.isEmpty ? colors.surface : colors.accent,
          shape: BoxShape.circle,
        ),
        child: name.isEmpty
            ? StrokeIcon(
                StrokeIcon.person,
                size: size * 0.41,
                color: colors.text,
              )
            : Text(
                name.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: AppType.serif(size: size * 0.44, color: colors.onAccent),
              ),
      ),
    );
  }
}
