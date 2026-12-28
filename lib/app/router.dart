import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../home/home_screen.dart';
import '../mine/mine_screen.dart';
import '../reader/reader_screen.dart';
import '../screens/placeholder_screen.dart';
import '../search/search_screen.dart';
import '../shell/app_shell.dart';
import '../shell/destination.dart';
import '../threads/thread_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Destination.home.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          // Branch order must follow Destination.values; AppShell relies on it.
          for (final destination in Destination.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: destination.path,
                  builder: (context, state) => switch (destination) {
                    Destination.home => const HomeScreen(),
                    Destination.read => const ReaderScreen(),
                    Destination.mine => const MineScreen(),
                    _ => PlaceholderScreen(title: destination.label),
                  },
                  routes: [
                    if (destination == Destination.home) ...[
                      GoRoute(
                        path: 'search',
                        pageBuilder: (context, state) =>
                            const NoTransitionPage(child: SearchScreen()),
                      ),
                      GoRoute(
                        path: 'thread/:id',
                        pageBuilder: (context, state) => NoTransitionPage(
                          child: ThreadScreen(id: state.pathParameters['id']!),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
