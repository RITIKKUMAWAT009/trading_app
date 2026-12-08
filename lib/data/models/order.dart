import '../../core/money.dart';

enum OrderSide { buy, sell }

class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.qty,
    required this.price,
    required this.time,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int qty;

  /// Execution price (LTP at submission) in paise.
  final Paise price;
  final DateTime time;

  Paise get value => qty * price;

  Map<String, dynamic> toJson() => {
    'id': id,
    'symbol': symbol,
    'side': side.name,
    'qty': qty,
    'price': price,
    'time': time.millisecondsSinceEpoch,
  };

  factory Order.fromJson(Map<String, dynamic> j) => Order(
    id: j['id'] as String,
    symbol: j['symbol'] as String,
    side: OrderSide.values.byName(j['side'] as String),
    qty: j['qty'] as int,
    price: j['price'] as int,
    time: DateTime.fromMillisecondsSinceEpoch(j['time'] as int),
  );
}
