import '../core/theme.dart';

import 'package:flutter/material.dart';

import '../data/models/instrument.dart';
import 'live_price.dart';
import 'sparkline.dart';
import 'symbol_avatar.dart';

/// Dense row: symbol/name on the left, live LTP + change on the right.
class QuoteRow extends StatelessWidget {
  const QuoteRow({
    super.key,
    required this.symbol,
    this.onTap,
    this.leading,
    this.trailing,
    this.showSparkline = true,
  });

  final String symbol;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  /// Hidden where horizontal space is tight (e.g. watchlist rows with controls).
  final bool showSparkline;

  @override
  Widget build(BuildContext context) {
    final inst = kInstrumentBySymbol[symbol]!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            ?leading,
            SymbolAvatar(symbol),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    inst.symbol,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      letterSpacing: 0.2,
                    ),
                  ),
                  Text(
                    inst.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: kMuted),
                  ),
                ],
              ),
            ),
            if (showSparkline) ...[
              Sparkline(symbol: symbol),
              const SizedBox(width: 12),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FlashPrice(symbol: symbol),
                ChangeText(symbol: symbol),
              ],
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
