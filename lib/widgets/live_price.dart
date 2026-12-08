import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../core/theme.dart';
import '../data/feed/market_feed.dart';
import '../data/models/quote.dart';

/// LTP text that briefly flashes green (uptick) or red (downtick).
/// Binds to exactly one symbol's notifier, so only this widget rebuilds on a tick.
class FlashPrice extends StatefulWidget {
  const FlashPrice({
    super.key,
    required this.symbol,
    this.style,
    this.align = TextAlign.right,
  });

  final String symbol;
  final TextStyle? style;
  final TextAlign align;

  @override
  State<FlashPrice> createState() => _FlashPriceState();
}

class _FlashPriceState extends State<FlashPrice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late ValueNotifier<Quote> _notifier;
  late Quote _quote;
  MarketFeed? _feed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final feed = context.read<MarketFeed>();
    if (!identical(feed, _feed)) {
      _feed = feed;
      _bind();
    }
  }

  @override
  void didUpdateWidget(FlashPrice old) {
    super.didUpdateWidget(old);
    if (old.symbol != widget.symbol) {
      _unbind();
      _bind();
    }
  }

  void _bind() {
    _notifier = _feed!.quote(widget.symbol) as ValueNotifier<Quote>;
    _quote = _notifier.value;
    _ctrl.value = 1; // no flash on first paint / rebind
    _notifier.addListener(_onTick);
  }

  void _unbind() => _notifier.removeListener(_onTick);

  void _onTick() {
    setState(() => _quote = _notifier.value);
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _unbind();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flash = _quote.direction >= 0 ? kUp : kDown;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = Curves.easeOut.transform(_ctrl.value);
          final bg = _quote.direction == 0
              ? Colors.transparent
              : Color.lerp(
                  flash.withValues(alpha: 0.32),
                  Colors.transparent,
                  t,
                );
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              formatInr(_quote.ltp),
              textAlign: widget.align,
              style:
                  (widget.style ??
                          const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ))
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
            ),
          );
        },
      ),
    );
  }
}

/// Change and change % for a symbol; rebuilds only when that symbol ticks.
class ChangeText extends StatelessWidget {
  const ChangeText({super.key, required this.symbol});
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    return ValueListenableBuilder<Quote>(
      valueListenable: feed.quote(symbol),
      builder: (context, q, _) {
        final color = pnlColor(q.change);
        return Text(
          '${formatInr(q.change, sign: true, symbol: false)}  (${formatBp(q.changeBp, sign: true)})',
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }
}
