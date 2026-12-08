import '../../core/digits.dart';
import '../../core/money.dart';
import '../models/order.dart';

class OrderCheck {
  const OrderCheck({this.qty, this.error});

  /// Parsed quantity when the input is a valid positive integer.
  final int? qty;

  /// Human readable validation error, if any.
  final String? error;

  bool get isEmpty => qty == null && error == null;
  bool get isValid => qty != null && error == null;
}

const int kMaxQty = 1000000;

/// Pure validation used by both the ticket UI (live) and the store (authoritative).
OrderCheck validateOrder({
  required OrderSide side,
  required String qtyText,
  required Paise ltp,
  required Paise balance,
  required int heldQty,
}) {
  final text = normalizeDigits(qtyText.trim());
  if (text.isEmpty) return const OrderCheck();
  if (text.startsWith('-')) {
    return const OrderCheck(error: 'Quantity cannot be negative');
  }
  if (text.contains('.') || text.contains(',')) {
    return const OrderCheck(error: 'Quantity must be a whole number');
  }
  if (!RegExp(r'^\d+$').hasMatch(text)) {
    return const OrderCheck(error: 'Enter a valid quantity');
  }
  final qty = int.tryParse(text);
  if (qty == null || qty > kMaxQty) {
    return const OrderCheck(error: 'Maximum quantity is 10,00,000');
  }
  if (qty == 0) {
    return const OrderCheck(error: 'Quantity must be at least 1');
  }
  if (side == OrderSide.buy) {
    final cost = qty * ltp;
    if (cost > balance) {
      return OrderCheck(
        error:
            'Insufficient balance: need ${formatInr(cost)}, '
            'available ${formatInr(balance)}',
      );
    }
  } else {
    if (heldQty == 0) {
      return const OrderCheck(error: "You don't hold any shares of this stock");
    }
    if (qty > heldQty) {
      return OrderCheck(
        error: 'You hold only $heldQty share${heldQty == 1 ? '' : 's'}',
      );
    }
  }
  return OrderCheck(qty: qty);
}
