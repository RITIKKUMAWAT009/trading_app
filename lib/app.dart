import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/debug_settings.dart';
import 'core/navigation.dart';
import 'core/theme.dart';
import 'data/feed/market_feed.dart';
import 'data/stores/portfolio_store.dart';
import 'data/stores/watchlist_store.dart';
import 'features/holdings/holdings_screen.dart';
import 'features/markets/markets_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/watchlist/watchlist_screen.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({
    super.key,
    required this.feed,
    required this.portfolio,
    required this.watchlists,
  });

  final MarketFeed feed;
  final PortfolioStore portfolio;
  final WatchlistStore watchlists;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Don't burn CPU/battery generating ticks nobody can see; resume on return
    // (prices keep their last value, then the walk continues).
    _lifecycle = AppLifecycleListener(
      onResume: () => widget.feed.start(),
      onHide: () => widget.feed.stop(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<MarketFeed>.value(value: widget.feed),
        ChangeNotifierProvider<PortfolioStore>.value(value: widget.portfolio),
        ChangeNotifierProvider<WatchlistStore>.value(value: widget.watchlists),
      ],
      child: ValueListenableBuilder<bool>(
        valueListenable: showPerformanceOverlay,
        builder: (context, overlay, _) => MaterialApp(
          title: 'Trading App',
          debugShowCheckedModeBanner: false,
          showPerformanceOverlay: overlay,
          theme: buildTheme(),
          home: const HomeShell(),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int get _index => homeTab.value;

  @override
  void initState() {
    super.initState();
    homeTab.addListener(_onTab);
  }

  @override
  void dispose() {
    homeTab.removeListener(_onTab);
    super.dispose();
  }

  void _onTab() => setState(() {});

  static const _pages = <Widget>[
    MarketsScreen(),
    WatchlistScreen(),
    HoldingsScreen(),
    OrdersScreen(),
  ];

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    homeTab.value = i;
  }

  @override
  Widget build(BuildContext context) {
    // Only the active tab is built, so hidden tabs don't process ticks.
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOut,
        transitionBuilder: (child, anim) =>
            FadeTransition(opacity: anim, child: child),
        child: KeyedSubtree(key: ValueKey(_index), child: _pages[_index]),
      ),
      bottomNavigationBar: _FloatingNavBar(index: _index, onSelect: _select),
    );
  }
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final holdingsCount = context.select<PortfolioStore, int>(
      (s) => s.holdings.length,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Container(
          decoration: BoxDecoration(
            color: kSurface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: kBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              _NavItem(
                label: 'Markets',
                icon: Icons.candlestick_chart_outlined,
                activeIcon: Icons.candlestick_chart,
                selected: index == 0,
                onTap: () => onSelect(0),
              ),
              _NavItem(
                label: 'Watchlists',
                icon: Icons.bookmark_border_rounded,
                activeIcon: Icons.bookmark_rounded,
                selected: index == 1,
                onTap: () => onSelect(1),
              ),
              _NavItem(
                label: 'Holdings',
                icon: Icons.pie_chart_outline_rounded,
                activeIcon: Icons.pie_chart_rounded,
                selected: index == 2,
                badge: holdingsCount,
                onTap: () => onSelect(2),
              ),
              _NavItem(
                label: 'Orders',
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long,
                selected: index == 3,
                onTap: () => onSelect(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = selected ? kAccent : kMuted;
    Widget iconWidget = Icon(
      selected ? activeIcon : icon,
      color: color,
      size: 24,
    );
    if (badge > 0) {
      iconWidget = Badge(
        label: Text(
          '$badge',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
        ),
        backgroundColor: kUp,
        textColor: kBg,
        alignment: AlignmentDirectional.topEnd,
        offset: const Offset(10, -6),
        smallSize: 8,
        largeSize: 16,
        child: iconWidget,
      );
    }
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? kAccent.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: selected ? 1.1 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: iconWidget,
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
