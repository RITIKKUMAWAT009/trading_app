import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/money.dart';
import '../models/holding.dart';
import '../models/order.dart';
import 'order_validation.dart';

class OrderRejected implements Exception {
  OrderRejected(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Wallet balance, holdings and order history. Persisted to local storage.
class PortfolioStore extends ChangeNotifier {
  PortfolioStore(this._prefs) {
    _load();
  }

  static const _key = 'portfolio_v1';
  static const Paise startingBalance = 100000000; // ₹10,00,000.00

  final SharedPreferences _prefs;
  Paise _balance = startingBalance;
  final LinkedHashMap<String, Holding> _holdings = LinkedHashMap();
  final List<Order> _orders = []; // newest first
  int _orderSeq = 0;

  Paise get balance => _balance;
  List<Holding> get holdings => List.unmodifiable(_holdings.values);
  List<Order> get orders => List.unmodifiable(_orders);
  Holding? holdingOf(String symbol) => _holdings[symbol];
  int heldQty(String symbol) => _holdings[symbol]?.qty ?? 0;

  /// Executes a market order at [ltp]. Throws [OrderRejected] if invalid.
  Order placeOrder({
    required String symbol,
    required OrderSide side,
    required int qty,
    required Paise ltp,
    DateTime? now,
  }) {
    final check = validateOrder(
      side: side,
      qtyText: '$qty',
      ltp: ltp,
      balance: _balance,
      heldQty: heldQty(symbol),
    );
    if (!check.isValid) throw OrderRejected(check.error ?? 'Invalid order');

    final value = qty * ltp;
    final existing = _holdings[symbol];
    if (side == OrderSide.buy) {
      _balance -= value;
      _holdings[symbol] = Holding(
        symbol: symbol,
        qty: (existing?.qty ?? 0) + qty,
        invested: (existing?.invested ?? 0) + value,
      );
    } else {
      final h = existing!;
      _balance += value;
      final remaining = h.qty - qty;
      if (remaining == 0) {
        _holdings.remove(symbol);
      } else {
        // Reduce cost basis proportionally; average cost is unchanged.
        final removedCost = divRound(h.invested * qty, h.qty);
        _holdings[symbol] = Holding(
          symbol: symbol,
          qty: remaining,
          invested: h.invested - removedCost,
        );
      }
    }

    final time = now ?? DateTime.now();
    final order = Order(
      id: '${time.millisecondsSinceEpoch}-${_orderSeq++}',
      symbol: symbol,
      side: side,
      qty: qty,
      price: ltp,
      time: time,
    );
    _orders.insert(0, order);
    _save();
    notifyListeners();
    return order;
  }

  /// Resets wallet, holdings and order history (demo helper).
  void resetAccount() {
    _balance = startingBalance;
    _holdings.clear();
    _orders.clear();
    _save();
    notifyListeners();
  }

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _balance = j['balance'] as int;
      _orderSeq = (j['orderSeq'] as int?) ?? 0;
      for (final h in (j['holdings'] as List)) {
        final holding = Holding.fromJson(h as Map<String, dynamic>);
        _holdings[holding.symbol] = holding;
      }
      _orders.addAll(
        (j['orders'] as List).map(
          (o) => Order.fromJson(o as Map<String, dynamic>),
        ),
      );
    } catch (e) {
      // Corrupt data: fall back to a clean account rather than crash.
      debugPrint('PortfolioStore: failed to restore state ($e)');
      _balance = startingBalance;
      _holdings.clear();
      _orders.clear();
    }
  }

  void _save() {
    _prefs.setString(
      _key,
      jsonEncode({
        'balance': _balance,
        'orderSeq': _orderSeq,
        'holdings': _holdings.values.map((h) => h.toJson()).toList(),
        'orders': _orders.map((o) => o.toJson()).toList(),
      }),
    );
  }
}
