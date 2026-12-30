import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/routes.dart';
import '../shell/destination.dart';
import 'account.dart';
import 'account_avatar.dart';

/// Opens the profile and the settings, from the top of a tab.
class SettingsButton extends ConsumerWidget {
  const SettingsButton({required this.from, super.key});

  final Destination from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => context.go(AppRoutes.settings(from));
    return Semantics(
      container: true,
      button: true,
      label: 'Profile and settings',
      excludeSemantics: true,
      onTap: open,
      child: InkResponse(
        onTap: open,
        radius: 22,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: AccountAvatar(ref.watch(accountProvider).value, size: 44),
          ),
        ),
      ),
    );
  }
}
