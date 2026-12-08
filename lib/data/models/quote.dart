import '../../core/money.dart';

class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.prevClose,
    this.direction = 0,
    this.seq = 0,
  });

  final String symbol;
  final Paise ltp;
  final Paise prevClose;

  /// +1 last tick went up, -1 down, 0 none yet.
  final int direction;

  /// Monotonic tick counter for this symbol.
  final int seq;

  Paise get change => ltp - prevClose;
  int get changeBp => basisPoints(change, prevClose);
}
