import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'breakpoints.dart';
import 'destination.dart';
import 'navigation_item.dart';

/// Main navigation around the current screen: a tab bar on phones, a rail on
/// anything wider.
class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final size = ScreenSize.fromWidth(MediaQuery.sizeOf(context).width);
    final compact = size == ScreenSize.compact;
    final items = [
      for (final destination in Destination.visibleOn(size))
        NavigationItem(
          destination: destination,
          selected: destination.index == navigationShell.currentIndex,
          minHeight: compact ? 48 : 56,
          onTap: () => navigationShell.goBranch(
            destination.index,
            // Tapping the open tab again returns to its first screen.
            initialLocation: destination.index == navigationShell.currentIndex,
          ),
        ),
    ];

    return Scaffold(
      // The shell keeps one position in the tree when the layout changes, so
      // resizing the window does not reset the open screen.
      body: _Glow(
        color: colors.glow,
        child: Row(
          children: [
            if (!compact) _Rail(items: items),
            Expanded(key: const ValueKey('content'), child: navigationShell),
          ],
        ),
      ),
      bottomNavigationBar: compact ? _TabBar(items: items) : null,
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final inset = MediaQuery.viewPaddingOf(context);
    return Material(
      color: colors.background,
      shape: Border(top: BorderSide(color: colors.hairline)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          6 + inset.left,
          7,
          6 + inset.right,
          max(14, inset.bottom),
        ),
        child: Row(children: [for (final item in items) Expanded(child: item)]),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: 76,
          height: double.infinity,
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                spacing: 8,
                children: [
                  for (final item in items) SizedBox(width: 60, child: item),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The green theme's light: `radial-gradient(ellipse 90% 300px at 50% 0)`.
class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.child});

  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _GlowPainter(color), child: child);
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.color);

  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final color = this.color;
    if (color == null || size.isEmpty) return;
    const radius = 300.0;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, 0)
      ..scale(size.width * 0.9 / radius, 1)
      ..drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) => oldDelegate.color != color;
}
