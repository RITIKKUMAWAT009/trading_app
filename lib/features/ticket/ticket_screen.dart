import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/digits.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/feed/market_feed.dart';
import '../../data/models/holding.dart';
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
  static const _quickAdds = [1, 5, 10, 25];

  final _qtyCtrl = TextEditingController();
  late OrderSide _side = widget.initialSide;
  String? _submitError;

  bool get _isBuy => _side == OrderSide.buy;
  Color get _accent => _isBuy ? kUp : kDown;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  OrderCheck _check(Paise ltp, PortfolioStore store) => validateOrder(
    side: _side,
    qtyText: _qtyCtrl.text,
    ltp: ltp,
    balance: store.balance,
    heldQty: store.heldQty(widget.symbol),
  );

  void _setQty(int qty) {
    final text = qty <= 0 ? '' : '$qty';
    _qtyCtrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    HapticFeedback.selectionClick();
    setState(() => _submitError = null);
  }

  /// Current quantity if the field holds a valid whole number, else 0.
  int get _currentQty =>
      int.tryParse(normalizeDigits(_qtyCtrl.text.trim())) ?? 0;

  void _add(int delta) =>
      _setQty((_currentQty + delta).clamp(0, kMaxQty).toInt());

  void _max() {
    final feed = context.read<MarketFeed>();
    final store = context.read<PortfolioStore>();
    final ltp = feed.latest(widget.symbol).ltp;
    final max = _isBuy
        ? (store.balance ~/ ltp).clamp(0, kMaxQty).toInt()
        : store.heldQty(widget.symbol);
    if (max == 0) {
      HapticFeedback.heavyImpact();
      setState(
        () => _submitError = _isBuy
            ? 'Not enough balance to buy even 1 share'
            : "You don't hold any shares of this stock",
      );
      return;
    }
    _setQty(max);
  }

  void _submit() {
    final feed = context.read<MarketFeed>();
    final store = context.read<PortfolioStore>();
    // Executes at the LTP at the moment of submission.
    final ltp = feed.latest(widget.symbol).ltp;
    final check = _check(ltp, store);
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
      HapticFeedback.mediumImpact();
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
    final holding = store.holdingOf(widget.symbol);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: Text('${_isBuy ? 'Buy' : 'Sell'} ${inst.symbol}'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            _Header(inst: inst),
            const SizedBox(height: 16),
            _SideToggle(
              side: _side,
              onChanged: (s) {
                HapticFeedback.selectionClick();
                setState(() {
                  _side = s;
                  _submitError = null;
                });
              },
            ),
            if (holding != null) ...[
              const SizedBox(height: 12),
              _PositionCard(holding: holding, symbol: widget.symbol),
            ],
            const SizedBox(height: 20),
            const Text(
              'Quantity',
              style: TextStyle(color: kMuted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            // The field lives OUTSIDE the per-tick builder so ticks never rebuild
            // it (rebuilding an active text field every tick can drop keystrokes).
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StepButton(icon: Icons.remove, onTap: () => _add(-1)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: _qtyKeyboard,
                      inputFormatters: _qtyFormatters,
                      textAlign: TextAlign.center,
                      onChanged: (_) => setState(() => _submitError = null),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        fontFeatures: kTabular,
                      ),
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: const TextStyle(color: kBorder),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: _accent, width: 1.6),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _StepButton(icon: Icons.add, onTap: () => _add(1)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final n in _quickAdds)
                  ActionChip(label: Text('+$n'), onPressed: () => _add(n)),
                ActionChip(
                  label: Text(_isBuy ? 'Max' : 'All'),
                  avatar: Icon(Icons.bolt, size: 16, color: _accent),
                  onPressed: _max,
                ),
              ],
            ),
            // Rebuilds on every tick for this symbol so validation, order value
            // and balance projections stay live.
            ValueListenableBuilder<Quote>(
              valueListenable: feed.quote(widget.symbol),
              builder: (context, q, _) {
                final check = _check(q.ltp, store);
                final error = check.error ?? _submitError;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 160),
                      alignment: Alignment.topCenter,
                      child: error == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: _ErrorBanner(error),
                            ),
                    ),
                    const SizedBox(height: 16),
                    _Summary(
                      isBuy: _isBuy,
                      ltp: q.ltp,
                      qty: check.qty,
                      balance: store.balance,
                      holding: holding,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ValueListenableBuilder<Quote>(
              valueListenable: feed.quote(widget.symbol),
              builder: (context, q, _) {
                final check = _check(q.ltp, store);
                final label = check.qty == null
                    ? '${_isBuy ? 'Buy' : 'Sell'} at market'
                    : '${_isBuy ? 'Buy' : 'Sell'} ${check.qty} · ${formatInr(check.qty! * q.ltp)}';
                return FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: kBg,
                    disabledBackgroundColor: kSurfaceHi,
                    disabledForegroundColor: kMuted,
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: check.isValid ? _submit : null,
                  child: Text(label),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.inst});
  final Instrument inst;

  @override
  Widget build(BuildContext context) {
    return Card(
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
                  symbol: inst.symbol,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                ChangeText(symbol: inst.symbol),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Two big colour-coded buttons: green Buy, red Sell.
class _SideToggle extends StatelessWidget {
  const _SideToggle({required this.side, required this.onChanged});
  final OrderSide side;
  final ValueChanged<OrderSide> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(OrderSide s, String label, Color color) {
      final selected = side == s;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(s),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: selected ? color : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: selected ? kBg : kMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kBorder),
      ),
      child: Row(
        children: [
          seg(OrderSide.buy, 'BUY', kUp),
          seg(OrderSide.sell, 'SELL', kDown),
        ],
      ),
    );
  }
}

/// Shows what you already own, with live P&L.
class _PositionCard extends StatelessWidget {
  const _PositionCard({required this.holding, required this.symbol});
  final Holding holding;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kBorder),
      ),
      child: ValueListenableBuilder<Quote>(
        valueListenable: feed.quote(symbol),
        builder: (context, q, _) {
          final pnl = holding.pnl(q.ltp);
          return Row(
            children: [
              const Icon(Icons.work_outline_rounded, size: 18, color: kMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You own ${holding.qty} @ ${formatInr(holding.avgCost)}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              Text(
                '${formatInr(pnl, sign: true)} (${formatBp(holding.pnlBp(q.ltp), sign: true)})',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: pnlColor(pnl),
                  fontFeatures: kTabular,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kSurfaceHi,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: kBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 56, child: Icon(icon, size: 24)),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: kDown.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kDown.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 18, color: kDown),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: kDown, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Before/after view of the order: value, balance and position.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.isBuy,
    required this.ltp,
    required this.qty,
    required this.balance,
    required this.holding,
  });

  final bool isBuy;
  final Paise ltp;
  final int? qty;
  final Paise balance;
  final Holding? holding;

  @override
  Widget build(BuildContext context) {
    final value = qty == null ? null : qty! * ltp;
    final held = holding?.qty ?? 0;

    final rows = <Widget>[
      _InfoRow('Price (LTP)', formatInr(ltp)),
      _InfoRow(
        'Order value',
        value == null ? '—' : formatInr(value),
        bold: true,
      ),
      const Divider(height: 24),
      _InfoRow('Available balance', formatInr(balance)),
      if (value != null)
        _InfoRow(
          'Balance after',
          formatInr(isBuy ? balance - value : balance + value),
        ),
      if (!isBuy) _InfoRow('Shares held', '$held'),
      if (!isBuy && qty != null) _InfoRow('Shares after', '${held - qty!}'),
      if (isBuy && qty != null && holding != null)
        _InfoRow(
          'New avg cost',
          formatInr(divRound(holding!.invested + value!, held + qty!)),
        ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: rows),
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
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            fontSize: bold ? 17 : 14,
            fontFeatures: kTabular,
          ),
        ),
      ],
    ),
  );
}
