import 'package:material_ui/material_ui.dart';

import '../app/app_info.dart';
import '../theme/app_colors.dart';
import '../widgets/sheet_parts.dart';

/// Asks whether to close the app. Going back once more means staying.
Future<bool> askToLeave(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppColors.of(context).surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                const SheetTitle('Leave $appName?'),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: SheetButton(
                        label: 'Leave',
                        onTap: () => Navigator.of(context).pop(true),
                      ),
                    ),
                    Expanded(
                      child: SheetButton(
                        label: 'Stay',
                        primary: true,
                        onTap: () => Navigator.of(context).pop(false),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ) ??
    false;
