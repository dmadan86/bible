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
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Padding(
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
        ),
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

/// Items side by side, scrolled by touch, trackpad or dragging with a mouse.
class SidewaysRow extends StatelessWidget {
  const SidewaysRow({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: children,
        ),
      ),
    );
  }
}
