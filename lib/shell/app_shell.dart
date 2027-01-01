import 'dart:math';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/motion.dart';
import 'bars.dart';
import 'breakpoints.dart';
import 'destination.dart';
import 'leave_dialog.dart';
import 'navigation_item.dart';

/// Main navigation around the current screen: a tab bar on phones, a rail on
/// anything wider.
class AppShell extends StatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with TickerProviderStateMixin {
  late final _bars = Bars(vsync: this);

  /// Runs from 0 to 1 as another tab appears.
  late final _arrival = AnimationController(
    vsync: this,
    duration: Motion.page,
    value: 1,
  );
  late final _arrivalOpacity = _arrival.drive(CurveTween(curve: Motion.curve));

  /// Tabs to go back through, the latest at the end, each at most once.
  final _visited = <int>[];

  /// The system's back button, once the open tab shows its first screen: the
  /// tab before this one, then Home, and from there out of the app.
  Future<void> _back() async {
    final shell = widget.navigationShell;
    if (shell.currentIndex != Destination.home.index) {
      final previous = _visited.lastOrNull ?? Destination.home.index;
      shell.goBranch(previous);
    } else if (await askToLeave(context)) {
      await SystemNavigator.pop();
    }
  }

  void _remember(int left, int opened) {
    if (opened == Destination.home.index) {
      _visited.clear();
    } else if (_visited.lastOrNull == opened) {
      _visited.removeLast();
    } else {
      _visited
        ..remove(opened)
        ..remove(left)
        ..add(left);
    }
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.navigationShell.currentIndex ==
        widget.navigationShell.currentIndex) {
      return;
    }
    _remember(
      oldWidget.navigationShell.currentIndex,
      widget.navigationShell.currentIndex,
    );
    _bars.show();
    if (!MediaQuery.disableAnimationsOf(context)) _arrival.forward(from: 0);
  }

  @override
  void dispose() {
    _arrival.dispose();
    _bars.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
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

    final canHide =
        compact &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    if (!canHide) _bars.show();
    // The text of the reader runs on under the tab bar, which can slide away.
    // Every other screen ends above it.
    final reading = navigationShell.currentIndex == Destination.read.index;

    final scaffold = Scaffold(
      extendBody: true,
      // The shell keeps one position in the tree when the layout changes, so
      // resizing the window does not reset the open screen.
      body: _Glow(
        color: colors.glow,
        child: Row(
          children: [
            if (!compact) _Rail(items: items),
            Expanded(
              key: const ValueKey('content'),
              child: BarsScope(
                bars: _bars,
                canHide: canHide,
                systemInset: compact
                    ? MediaQuery.viewPaddingOf(context).bottom
                    : 0,
                child: FadeTransition(
                  opacity: _arrivalOpacity,
                  child: SafeArea(
                    left: false,
                    top: false,
                    right: false,
                    bottom: compact && !reading,
                    child: navigationShell,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: compact
          ? _TabBar(items: items, shown: _bars.shown)
          : null,
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: scaffold,
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.items, required this.shown});

  final List<Widget> items;
  final Animation<double> shown;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final inset = MediaQuery.viewPaddingOf(context);
    return AnimatedBuilder(
      animation: shown,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(0, 1 - shown.value),
        // Text never runs under the system's own buttons.
        child: Transform.translate(
          offset: Offset(0, -inset.bottom * (1 - shown.value)),
          child: child,
        ),
      ),
      child: Material(
        color: colors.background,
        shape: Border(top: BorderSide(color: colors.hairline)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            6 + inset.left,
            7,
            6 + inset.right,
            max(14, inset.bottom),
          ),
          child: AnimatedBuilder(
            animation: shown,
            builder: (context, child) =>
                IgnorePointer(ignoring: shown.value < 0.5, child: child),
            child: FadeTransition(
              opacity: shown,
              child: Row(
                children: [for (final item in items) Expanded(child: item)],
              ),
            ),
          ),
        ),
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
