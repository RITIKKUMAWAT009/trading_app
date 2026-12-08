import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/digits.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/feed/market_feed.dart';
import '../../data/models/instrument.dart';
import '../../data/models/order.dart';
import '../../data/models/quote.dart';
import '../../data/stores/order_validation.dart';
import '../../data/stores/portfolio_store.dart';
import '../../widgets/live_price.dart';
import '../../widgets/symbol_avatar.dart';
import 'order_confirmation_screen.dart';

class TicketScreen extends StatefulWidget {
  const TicketScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  static final _qtyFormatters = <TextInputFormatter>[
    const NormalizeDigitsFormatter(),
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-,]')),
  ];
  static const _qtyKeyboard = TextInputType.numberWithOptions(
    signed: true,
    decimal: true,
  );
  final _qtyCtrl = TextEditingController();
  late OrderSide _side = widget.initialSide;
  String? _submitError;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final feed = context.read<MarketFeed>();
    final store = context.read<PortfolioStore>();
    // Executes at the LTP at the moment of submission.
    final ltp = feed.latest(widget.symbol).ltp;
    final check = validateOrder(
      side: _side,
      qtyText: _qtyCtrl.text,
      ltp: ltp,
      balance: store.balance,
      heldQty: store.heldQty(widget.symbol),
    );
    if (!check.isValid) {
      setState(() => _submitError = check.error ?? 'Enter a quantity');
      return;
    }
    try {
      final order = store.placeOrder(
        symbol: widget.symbol,
        side: _side,
        qty: check.qty!,
        ltp: ltp,
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OrderConfirmationScreen(order: order),
        ),
      );
    } on OrderRejected catch (e) {
      setState(() => _submitError = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    final store = context.watch<PortfolioStore>();
    final inst = kInstrumentBySymbol[widget.symbol]!;
    final held = store.heldQty(widget.symbol);
    final isBuy = _side == OrderSide.buy;
    final accent = isBuy ? kUp : kDown;

    return Scaffold(
      appBar: AppBar(title: Text('${isBuy ? 'Buy' : 'Sell'} ${inst.symbol}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    SymbolAvatar(inst.symbol, size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            inst.symbol,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            inst.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: kMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FlashPrice(
                          symbol: widget.symbol,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        ChangeText(symbol: widget.symbol),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<OrderSide>(
              segments: const [
                ButtonSegment(value: OrderSide.buy, label: Text('BUY')),
                ButtonSegment(value: OrderSide.sell, label: Text('SELL')),
              ],
              selected: {_side},
              onSelectionChanged: (s) => setState(() {
                _side = s.first;
                _submitError = null;
              }),
            ),
            const SizedBox(height: 16),
            // The field lives OUTSIDE the per-tick builder so ticks never rebuild it
            // (rebuilding an active text field every tick can drop keystrokes).
            TextField(
              controller: _qtyCtrl,
              keyboardType: _qtyKeyboard,
              inputFormatters: _qtyFormatters,
              onChanged: (_) => setState(() => _submitError = null),
              decoration: const InputDecoration(
                labelText: 'Quantity',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            // Rebuilds on every tick for this symbol so validation + order value stay live.
            ValueListenableBuilder<Quote>(
              valueListenable: feed.quote(widget.symbol),
              builder: (context, q, _) {
                final check = validateOrder(
                  side: _side,
                  qtyText: _qtyCtrl.text,
                  ltp: q.ltp,
                  balance: store.balance,
                  heldQty: held,
                );
                final error = check.error ?? _submitError;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 4),
                        child: Text(
                          error,
                          style: const TextStyle(color: kDown, fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _InfoRow('Price (LTP)', formatInr(q.ltp)),
                            _InfoRow(
                              'Order value',
                              check.qty == null
                                  ? '—'
                                  : formatInr(check.qty! * q.ltp),
                              bold: true,
                            ),
                            const Divider(height: 24),
                            if (isBuy)
                              _InfoRow(
                                'Available balance',
                                formatInr(store.balance),
                              )
                            else
                              _InfoRow('Shares held', '$held'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                      ),
                      onPressed: check.isValid ? _submit : null,
                      child: Text('${isBuy ? 'Buy' : 'Sell'} at market'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: kMuted)),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            fontSize: bold ? 16 : 14,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}
