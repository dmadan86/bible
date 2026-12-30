import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_type.dart';
import 'cover_card.dart';

/// A titled row of covers that runs off the edge of the screen.
class Shelf extends StatelessWidget {
  const Shelf({
    required this.title,
    required this.covers,
    required this.onOpen,
    this.eyebrow,
    super.key,
  });

  final String? eyebrow;
  final String title;
  final List<Cover> covers;
  final ValueChanged<Cover> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        ShelfTitle(title: title, eyebrow: eyebrow),
        SidewaysRow(
          children: [
            for (final cover in covers)
              CoverCard(cover: cover, onTap: () => onOpen(cover)),
          ],
        ),
      ],
    );
  }
}

/// The heading of a row on Home, with a quiet line above it.
class ShelfTitle extends StatelessWidget {
  const ShelfTitle({required this.title, this.eyebrow, super.key});

  final String? eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: MergeSemantics(
        child: Semantics(
          header: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (eyebrow case final eyebrow?)
                Text(
                  eyebrow,
                  style: AppType.sans(size: 14, color: colors.textMuted),
                ),
              Text(
                title,
                style: AppType.sans(
                  size: 20,
                  weight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Items side by side, scrolled by touch, trackpad or dragging with a mouse.
class SidewaysRow extends StatelessWidget {
  const SidewaysRow({required List<Widget> this.children, super.key})
    : tallest = null,
      count = 0,
      itemBuilder = null;

  /// Builds only the items near the screen, for rows with many pictures. The
  /// row is as high as [tallest], which is never shown.
  const SidewaysRow.builder({
    required Widget this.tallest,
    required this.count,
    required NullableIndexedWidgetBuilder this.itemBuilder,
    super.key,
  }) : children = null;

  static const _padding = EdgeInsets.symmetric(horizontal: 20);
  static const _gap = 12.0;

  final List<Widget>? children;
  final Widget? tallest;
  final int count;
  final NullableIndexedWidgetBuilder? itemBuilder;

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: switch (children) {
        final children? => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: _padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _gap,
            children: children,
          ),
        ),
        null => Stack(
          children: [
            Visibility(
              visible: false,
              maintainState: true,
              maintainAnimation: true,
              maintainSize: true,
              child: tallest!,
            ),
            Positioned.fill(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: _padding,
                itemCount: count,
                separatorBuilder: (_, _) => const SizedBox(width: _gap),
                itemBuilder: (context, index) => Align(
                  alignment: Alignment.topLeft,
                  child: itemBuilder!(context, index),
                ),
              ),
            ),
          ],
        ),
      },
    );
  }
}
