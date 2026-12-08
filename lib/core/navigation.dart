import 'package:flutter/foundation.dart';

/// Indices of the bottom-navigation tabs.
abstract final class AppTab {
  static const markets = 0;
  static const watchlists = 1;
  static const holdings = 2;
  static const orders = 3;
}

/// Currently selected home tab. Screens pushed above the shell (e.g. the order
/// confirmation) can switch tabs by setting this before popping back.
final ValueNotifier<int> homeTab = ValueNotifier(AppTab.markets);
