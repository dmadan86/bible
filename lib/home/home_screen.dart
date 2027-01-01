import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../account/settings_button.dart';
import '../ads/home_ad.dart';
import '../app/routes.dart';
import '../bible/reference.dart';
import '../content/notice_card.dart';
import '../moments/daily_card.dart';
import '../moments/moments.dart';
import '../moments/topic_shelf.dart';
import '../progress/home_progress.dart';
import '../reader/reader_controller.dart';
import '../reader/reminder_sheets.dart';
import '../settings/settings.dart';
import '../shell/destination.dart';
import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import '../widgets/round_button.dart';
import '../widgets/stroke_icon.dart';
import 'hero_banner.dart';
import 'home_content.dart';
import 'home_shelves.dart';
import 'shelf.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threads = ref.watch(threadsProvider).value ?? const [];
    final collections = ref.watch(collectionsProvider).value ?? const [];
    final recent = ref.watch(continueReadingProvider);
    final related = ref.watch(relatedProvider).value;
    final hasMoments = ref.watch(momentsProvider).hasValue;
    final topTen = ref.watch(topTenProvider);
    final accent = ref.watch(settingsProvider.select((s) => s.accent));

    void open(Reference place) {
      ref.read(readerProvider.notifier).goTo(place);
      context.go(Destination.read.path);
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const _Header(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 6, bottom: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const NoticeCard(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 30,
                    children: [
                      if (hasMoments) const DailyCard(),
                      if (recent.isNotEmpty)
                        Shelf(
                          title: 'Pick up where you left off',
                          covers: recent,
                          onOpen: (cover) => open(cover.openAt),
                        ),
                      if (hasMoments) const TopicShelf(),
                      if (threads.isNotEmpty)
                        SidewaysRow(
                          children: [
                            for (final thread in threads)
                              HeroBanner(
                                banner: thread.banner,
                                accent: accent,
                                onTap: () =>
                                    context.go(AppRoutes.thread(thread.id)),
                              ),
                          ],
                        ),
                      for (final collection in collections)
                        Shelf(
                          eyebrow: collection.eyebrow,
                          title: collection.title,
                          covers: collection.covers,
                          onOpen: (cover) => open(cover.openAt),
                        ),
                      if (related != null && related.covers.isNotEmpty)
                        Shelf(
                          title: 'Because you read ${related.source.title}',
                          covers: related.covers,
                          onOpen: (cover) => open(cover.openAt),
                        ),
                      if (topTenEnabled && topTen.isNotEmpty)
                        Shelf(
                          title: 'Top 10 in India this week',
                          covers: topTen,
                          onOpen: (cover) => open(cover.openAt),
                        ),
                      const HomeProgress(),
                    ],
                  ),
                  const HomeAd(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 12, 14 and 8 in the design. The buttons reach 2 px past their circles.
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
      child: Row(
        spacing: 2,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Home',
                  style: AppType.serif(
                    size: 26,
                    weight: FontWeight.w500,
                    color: AppColors.of(context).text,
                  ),
                ),
              ),
            ),
          ),
          RoundButton(
            label: 'Search',
            shapes: StrokeIcon.search,
            onTap: () => context.go(AppRoutes.search),
          ),
          RoundButton(
            label: 'Reminders',
            shapes: StrokeIcon.bell,
            onTap: () => showReminders(context),
          ),
          const SettingsButton(from: Destination.home),
        ],
      ),
    );
  }
}
