import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/feed/market_feed.dart';
import 'data/stores/portfolio_store.dart';
import 'data/stores/watchlist_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final feed = MarketFeed()..start();
  runApp(
    TradingApp(
      feed: feed,
      portfolio: PortfolioStore(prefs),
      watchlists: WatchlistStore(prefs),
    ),
  );
}
