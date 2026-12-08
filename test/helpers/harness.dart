import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/theme.dart';
import 'package:trading_app/data/feed/market_feed.dart';
import 'package:trading_app/data/stores/portfolio_store.dart';
import 'package:trading_app/data/stores/watchlist_store.dart';

/// Everything a screen needs, with a feed that is NOT running on a timer so
/// tests drive ticks deterministically via [MarketFeed.tickOnce].
class Harness {
  Harness._(this.feed, this.portfolio, this.watchlists);

  final MarketFeed feed;
  final PortfolioStore portfolio;
  final WatchlistStore watchlists;

  static Future<Harness> create() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return Harness._(
      MarketFeed(random: Random(7)),
      PortfolioStore(prefs),
      WatchlistStore(prefs),
    );
  }

  Widget wrap(Widget child) => MultiProvider(
        providers: [
          Provider<MarketFeed>.value(value: feed),
          ChangeNotifierProvider<PortfolioStore>.value(value: portfolio),
          ChangeNotifierProvider<WatchlistStore>.value(value: watchlists),
        ],
        child: MaterialApp(theme: buildTheme(), home: child),
      );
}
