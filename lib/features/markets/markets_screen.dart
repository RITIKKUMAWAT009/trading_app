import '../../core/theme.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/debug_settings.dart';
import '../../data/feed/market_feed.dart';
import '../../data/models/instrument.dart';
import '../../widgets/quote_row.dart';
import '../ticket/open_ticket.dart';

class MarketsScreen extends StatelessWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: feed.measuredTps,
            builder: (_, tps, _) => Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  '$tps ticks/s',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => _showFeedSettings(context, feed),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: kInstruments.length,
        separatorBuilder: (_, _) => const Divider(indent: 68, endIndent: 16),
        itemBuilder: (context, i) {
          final symbol = kInstruments[i].symbol;
          return QuoteRow(
            key: ValueKey(symbol),
            symbol: symbol,
            onTap: () => openTicket(context, symbol),
          );
        },
      ),
    );
  }

  void _showFeedSettings(BuildContext context, MarketFeed feed) {
    const rates = [0.5, 1.0, 2.0, 5.0, 10.0, 20.0];
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ValueListenableBuilder<double>(
            valueListenable: feed.tickRate,
            builder: (_, rate, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tick rate (per stock / second)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '≈ ${(rate * kInstruments.length).round()} ticks/s overall. '
                  '5+ per stock is the stress level.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final r in rates)
                      ChoiceChip(
                        label: Text('$r/s'),
                        selected: rate == r,
                        onSelected: (_) => feed.tickRate.value = r,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<bool>(
                  valueListenable: showPerformanceOverlay,
                  builder: (_, on, _) => SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Performance overlay'),
                    subtitle: const Text('Shows UI / raster frame times'),
                    value: on,
                    onChanged: (v) => showPerformanceOverlay.value = v,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
