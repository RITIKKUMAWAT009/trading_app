import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/feed/market_feed.dart';
import '../../data/models/holding.dart';
import '../../data/models/instrument.dart';
import '../../data/models/order.dart';
import '../../data/models/quote.dart';
import '../../data/stores/portfolio_store.dart';
import '../../widgets/symbol_avatar.dart';
import '../ticket/open_ticket.dart';

enum HoldingSort { pnl, symbol, value }

class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({super.key});

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  HoldingSort _sort = HoldingSort.pnl;
  bool _desc = true; // default: P&L descending

  /// Ordered symbols. Re-sorted on a throttle (not per tick) and only notifies
  /// when the order actually changes, so the list isn't rebuilt on every tick.
  final ValueNotifier<List<String>> _order = ValueNotifier(const []);
  Timer? _resortTimer;
  late final PortfolioStore _store;

  @override
  void initState() {
    super.initState();
    _store = context.read<PortfolioStore>();
    // Holdings changed (order placed): re-sort immediately. Price moves are
    // handled by the throttled timer below.
    _store.addListener(_resort);
    _resortTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _resort(),
    );
    _resort();
  }

  @override
  void dispose() {
    _store.removeListener(_resort);
    _resortTimer?.cancel();
    _order.dispose();
    super.dispose();
  }

  void _resort() {
    if (!mounted) return;
    final feed = context.read<MarketFeed>();
    final holdings = context.read<PortfolioStore>().holdings;
    int cmp(Holding a, Holding b) {
      final la = feed.latest(a.symbol).ltp;
      final lb = feed.latest(b.symbol).ltp;
      switch (_sort) {
        case HoldingSort.pnl:
          return a.pnl(la).compareTo(b.pnl(lb));
        case HoldingSort.value:
          return a.currentValue(la).compareTo(b.currentValue(lb));
        case HoldingSort.symbol:
          return a.symbol.compareTo(b.symbol);
      }
    }

    final sorted = [...holdings]
      ..sort((a, b) {
        final c = cmp(a, b);
        final r = c != 0 ? c : a.symbol.compareTo(b.symbol);
        return _desc ? -r : r;
      });
    final symbols = sorted.map((h) => h.symbol).toList();
    if (!listEquals(symbols, _order.value)) _order.value = symbols;
  }

  void _setSort(HoldingSort s) {
    setState(() {
      if (_sort == s) {
        _desc = !_desc;
      } else {
        _sort = s;
        _desc = s != HoldingSort.symbol; // symbol defaults A→Z
      }
    });
    _resort();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PortfolioStore>();
    final holdings = store.holdings;

    return Scaffold(
      appBar: AppBar(title: const Text('Holdings')),
      body: holdings.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.pie_chart_outline, size: 56, color: kMuted),
                    SizedBox(height: 12),
                    Text('No holdings yet', style: TextStyle(fontSize: 16)),
                    SizedBox(height: 4),
                    Text(
                      'Buy a stock from Markets or a watchlist.',
                      style: TextStyle(color: kMuted),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                _SummaryCard(holdings: holdings),
                _SortBar(sort: _sort, desc: _desc, onSort: _setSort),
                const SizedBox(height: 4),
                const Divider(),
                Expanded(
                  child: ValueListenableBuilder<List<String>>(
                    valueListenable: _order,
                    builder: (context, symbols, _) {
                      // Fall back to unsorted until the first resort lands.
                      final list = symbols.length == holdings.length
                          ? symbols
                          : holdings.map((h) => h.symbol).toList();
                      return ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) =>
                            const Divider(indent: 64, endIndent: 16),
                        findItemIndexCallback: (key) {
                          if (key is ValueKey<String>) {
                            final i = list.indexOf(key.value);
                            return i < 0 ? null : i;
                          }
                          return null;
                        },
                        itemBuilder: (context, i) {
                          final h = store.holdingOf(list[i]);
                          if (h == null) return const SizedBox.shrink();
                          return _HoldingRow(
                            key: ValueKey(h.symbol),
                            holding: h,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.holdings});
  final List<Holding> holdings;

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    final listenable = Listenable.merge([
      for (final h in holdings) feed.quote(h.symbol),
    ]);
    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) {
        var invested = 0;
        var current = 0;
        for (final h in holdings) {
          invested += h.invested;
          current += h.currentValue(feed.latest(h.symbol).ltp);
        }
        final pnl = current - invested;
        final color = pnlColor(pnl);
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.18), kSurface],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total P&L',
                style: TextStyle(color: kMuted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                formatInr(pnl, sign: true),
                style: TextStyle(
                  color: color,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  fontFeatures: kTabular,
                ),
              ),
              Text(
                formatBp(basisPoints(pnl, invested), sign: true),
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _stat('Invested', formatInr(invested))),
                  Expanded(
                    child: _stat(
                      'Current value',
                      formatInr(current),
                      end: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stat(String label, String value, {bool end = false}) => Column(
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: kMuted, fontSize: 12)),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _SortBar extends StatelessWidget {
  const _SortBar({
    required this.sort,
    required this.desc,
    required this.onSort,
  });
  final HoldingSort sort;
  final bool desc;
  final ValueChanged<HoldingSort> onSort;

  @override
  Widget build(BuildContext context) {
    Widget chip(HoldingSort s, String label) => ChoiceChip(
      label: Text(sort == s ? '$label ${desc ? '↓' : '↑'}' : label),
      selected: sort == s,
      onSelected: (_) => onSort(s),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Text('Sort:', style: TextStyle(color: kMuted)),
          const SizedBox(width: 8),
          Wrap(
            spacing: 8,
            children: [
              chip(HoldingSort.pnl, 'P&L'),
              chip(HoldingSort.symbol, 'Symbol'),
              chip(HoldingSort.value, 'Value'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({super.key, required this.holding});
  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    final h = holding;
    const tab = [FontFeature.tabularFigures()];
    return InkWell(
      onTap: () => openTicket(context, h.symbol, side: OrderSide.sell),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SymbolAvatar(h.symbol, size: 36),
            ),
            const SizedBox(width: 12),
            // Only this row rebuilds when this symbol ticks.
            Expanded(
              child: ValueListenableBuilder<Quote>(
                valueListenable: feed.quote(h.symbol),
                builder: (context, q, _) {
                  final pnl = h.pnl(q.ltp);
                  final color = pnlColor(pnl);
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              kInstrumentBySymbol[h.symbol]!.symbol,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Text(
                            '${formatInr(pnl, sign: true)}  (${formatBp(h.pnlBp(q.ltp), sign: true)})',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w600,
                              fontFeatures: tab,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _cell('Qty', '${h.qty}'),
                          _cell('Avg', formatInr(h.avgCost)),
                          _cell('LTP', formatInr(q.ltp)),
                          _cell(
                            'Value',
                            formatInr(h.currentValue(q.ltp)),
                            end: true,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(String label, String value, {bool end = false}) => Column(
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: kMuted, fontSize: 11)),
      Text(
        value,
        style: const TextStyle(
          fontSize: 13,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}
