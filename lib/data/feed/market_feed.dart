import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/instrument.dart';
import '../models/quote.dart';

/// Mock market-data feed: the single source of price data for the whole app.
///
/// Each symbol owns a [ValueNotifier<Quote>], so widgets bound to one symbol
/// rebuild only when *that* symbol ticks. The feed runs for the whole app
/// lifetime, so any screen opened later reads a current price.
class MarketFeed {
  MarketFeed({Random? random, double ticksPerSecondPerStock = defaultRate})
    : _random = random ?? Random(),
      tickRate = ValueNotifier(ticksPerSecondPerStock) {
    for (final i in kInstruments) {
      _quotes[i.symbol] = ValueNotifier(
        Quote(symbol: i.symbol, ltp: i.basePrice, prevClose: i.basePrice),
      );
      _accumulator[i.symbol] = _random.nextDouble();
      _history[i.symbol] = [i.basePrice];
    }
  }

  /// Default ticks per second *per stock* (debug setting can change it).
  static const double defaultRate = 1;
  static const Duration _period = Duration(milliseconds: 50);

  /// NSE tick size: ₹0.05.
  static const int _tickSize = 5;

  final Random _random;
  final Map<String, ValueNotifier<Quote>> _quotes = {};
  final Map<String, double> _accumulator = {};

  /// Recent LTPs per symbol (oldest first) for sparklines.
  static const int historyLength = 60;
  final Map<String, List<int>> _history = {};

  /// Ticks per second per stock. Change at runtime to stress test.
  final ValueNotifier<double> tickRate;

  /// Measured total ticks/second across all stocks (updated once per second).
  final ValueNotifier<int> measuredTps = ValueNotifier(0);

  Timer? _timer;
  Timer? _statsTimer;
  int _ticksInWindow = 0;

  ValueListenable<Quote> quote(String symbol) {
    final q = _quotes[symbol];
    if (q == null) throw ArgumentError('Unknown symbol $symbol');
    return q;
  }

  Quote latest(String symbol) => _quotes[symbol]!.value;

  /// Recent prices, oldest first. Do not mutate.
  List<int> history(String symbol) => _history[symbol]!;

  bool get isRunning => _timer != null;

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(_period, (_) => _step());
    _statsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      measuredTps.value = _ticksInWindow;
      _ticksInWindow = 0;
    });
  }

  void stop() {
    _timer?.cancel();
    _statsTimer?.cancel();
    _timer = _statsTimer = null;
  }

  void dispose() {
    stop();
    for (final q in _quotes.values) {
      q.dispose();
    }
    tickRate.dispose();
    measuredTps.dispose();
  }

  void _step() {
    final perStep = tickRate.value * _period.inMilliseconds / 1000;
    for (final symbol in _quotes.keys) {
      var acc = _accumulator[symbol]! + perStep * (0.5 + _random.nextDouble());
      while (acc >= 1) {
        acc -= 1;
        tickOnce(symbol);
      }
      _accumulator[symbol] = acc;
    }
  }

  /// Emits exactly one tick for [symbol] (also used by tests).
  void tickOnce(String symbol) {
    final notifier = _quotes[symbol]!;
    final q = notifier.value;
    final base = kInstrumentBySymbol[symbol]!.basePrice;

    // Random walk (~0.03% per tick, roughly gaussian) with mild mean reversion.
    final noise =
        (_random.nextDouble() +
            _random.nextDouble() +
            _random.nextDouble() -
            1.5) /
        1.5; // approx -1..1
    final reversion = (base - q.ltp) / base * 0.05;
    final stepFraction = noise * 0.0006 + reversion * 0.01;
    var next = q.ltp + (q.ltp * stepFraction);
    // Snap to tick size.
    var snapped = (next / _tickSize).round() * _tickSize;
    if (snapped == q.ltp) {
      snapped += _random.nextBool() ? _tickSize : -_tickSize;
    }
    // ±10% circuit limits around previous close.
    final lo = ((q.prevClose * 0.9) / _tickSize).ceil() * _tickSize;
    final hi = ((q.prevClose * 1.1) / _tickSize).floor() * _tickSize;
    snapped = snapped.clamp(lo, hi);
    if (snapped == q.ltp) return;

    _ticksInWindow++;
    final h = _history[symbol]!;
    h.add(snapped);
    if (h.length > historyLength) h.removeAt(0);
    notifier.value = Quote(
      symbol: symbol,
      ltp: snapped,
      prevClose: q.prevClose,
      direction: snapped > q.ltp ? 1 : -1,
      seq: q.seq + 1,
    );
  }
}
