import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/stroke_icon.dart';
import 'account.dart';

/// The picture of whoever is signed in. Their first letter where there is no
/// picture or no connection, and the outline of a person for nobody.
class AccountAvatar extends StatelessWidget {
  const AccountAvatar(this.account, {this.size = 64, super.key});

  final Account? account;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final name = account?.title ?? '';
    final photo = account?.photo;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: name.isEmpty ? colors.surface : colors.accent,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            Center(
              child: name.isEmpty
                  ? StrokeIcon(
                      StrokeIcon.person,
                      size: size * 0.41,
                      color: colors.text,
                    )
                  : Text(
                      name.characters.first.toUpperCase(),
                      textScaler: TextScaler.noScaling,
                      style: AppType.serif(
                        size: size * 0.44,
                        color: colors.onAccent,
                      ),
                    ),
            ),
            if (photo != null)
              ClipOval(
                child: Image.network(
                  '$photo',
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
