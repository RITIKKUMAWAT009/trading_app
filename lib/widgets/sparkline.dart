import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/feed/market_feed.dart';

/// Tiny live price trend. Repaints (never rebuilds) when its symbol ticks.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.symbol,
    this.width = 56,
    this.height = 24,
  });

  final String symbol;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final feed = context.read<MarketFeed>();
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width, height),
        painter: _SparkPainter(feed, symbol),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.feed, this.symbol) : super(repaint: feed.quote(symbol));

  final MarketFeed feed;
  final String symbol;

  @override
  void paint(Canvas canvas, Size size) {
    final data = feed.history(symbol);
    if (data.length < 2) return;
    final lo = data.reduce(math.min);
    final hi = data.reduce(math.max);
    final range = math.max(hi - lo, 1);
    final up = feed.latest(symbol).change >= 0;
    final color = up ? kUp : kDown;

    final path = Path();
    for (var i = 0; i < data.length; i++) {
      final x = i / (MarketFeed.historyLength - 1) * size.width;
      final y = size.height - (data[i] - lo) / range * (size.height - 2) - 1;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.symbol != symbol || old.feed != feed;
}
