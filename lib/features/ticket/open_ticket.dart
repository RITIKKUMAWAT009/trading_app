import 'package:flutter/material.dart';

import '../../data/models/order.dart';
import 'ticket_screen.dart';

/// Opens the Buy/Sell ticket pre-filled with [symbol].
Future<void> openTicket(
  BuildContext context,
  String symbol, {
  OrderSide side = OrderSide.buy,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TicketScreen(symbol: symbol, initialSide: side),
    ),
  );
}
