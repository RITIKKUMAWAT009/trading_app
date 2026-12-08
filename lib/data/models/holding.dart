import '../../core/money.dart';

class Holding {
  const Holding({
    required this.symbol,
    required this.qty,
    required this.invested,
  });

  final String symbol;
  final int qty;

  /// Total cost basis in paise (exact; average cost is derived from it).
  final Paise invested;

  Paise get avgCost => divRound(invested, qty);

  Paise currentValue(Paise ltp) => qty * ltp;
  Paise pnl(Paise ltp) => currentValue(ltp) - invested;
  int pnlBp(Paise ltp) => basisPoints(pnl(ltp), invested);

  Map<String, dynamic> toJson() => {
    'symbol': symbol,
    'qty': qty,
    'invested': invested,
  };

  factory Holding.fromJson(Map<String, dynamic> j) => Holding(
    symbol: j['symbol'] as String,
    qty: j['qty'] as int,
    invested: j['invested'] as int,
  );
}
