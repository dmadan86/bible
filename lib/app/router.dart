import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../account/account_screen.dart';
import '../bible/book.dart';
import '../home/home_screen.dart';
import '../listen/listen_screen.dart';
import '../mine/marked_screen.dart';
import '../mine/mine_screen.dart';
import '../moments/topic_screen.dart';
import '../progress/progress_screen.dart';
import '../reader/reader_screen.dart';
import '../screens/placeholder_screen.dart';
import '../search/search_screen.dart';
import '../settings/about_screens.dart';
import '../shell/app_shell.dart';
import '../shell/destination.dart';
import '../threads/thread_screen.dart';
import 'fade_page.dart';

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
                  pageBuilder: (context, state) => FadePage(
                    key: state.pageKey,
                    child: switch (destination) {
                      Destination.home => const HomeScreen(),
                      Destination.read => const ReaderScreen(),
                      Destination.listen => const ListenScreen(),
                      Destination.mine => const MineScreen(),
                      _ => PlaceholderScreen(title: destination.label),
                    },
                  ),
                  routes: [
                    if (destination == Destination.mine) ...[
                      for (final (path, page) in const [
                        ('account', AccountScreen()),
                        ('sources', SourcesScreen()),
                        ('privacy', PrivacyScreen()),
                      ])
                        GoRoute(
                          path: path,
                          pageBuilder: (context, state) =>
                              FadePage(key: state.pageKey, child: page),
                        ),
                      GoRoute(
                        path: 'verses/:kind',
                        pageBuilder: (context, state) => FadePage(
                          key: state.pageKey,
                          child: MarkedScreen(
                            first:
                                MarkKind.values.asNameMap()[state
                                    .pathParameters['kind']] ??
                                MarkKind.all,
                          ),
                        ),
                      ),
                    ],
                    if (destination == Destination.home) ...[
                      GoRoute(
                        path: 'search',
                        pageBuilder: (context, state) => FadePage(
                          key: state.pageKey,
                          child: const SearchScreen(),
                        ),
                      ),
                      GoRoute(
                        path: 'progress/:book',
                        redirect: (context, state) =>
                            Book.values.asNameMap().containsKey(
                              state.pathParameters['book'],
                            )
                            ? null
                            : Destination.home.path,
                        pageBuilder: (context, state) => FadePage(
                          key: state.pageKey,
                          child: ProgressScreen(
                            book: Book.values.byName(
                              state.pathParameters['book']!,
                            ),
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'topic/:id',
                        pageBuilder: (context, state) => FadePage(
                          key: state.pageKey,
                          child: TopicScreen(id: state.pathParameters['id']!),
                        ),
                      ),
                      GoRoute(
                        path: 'thread/:id',
                        pageBuilder: (context, state) => FadePage(
                          key: state.pageKey,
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
