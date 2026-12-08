import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/money.dart';
import '../../core/navigation.dart';
import '../../core/theme.dart';
import '../../data/models/instrument.dart';
import '../../data/models/order.dart';
import '../../widgets/symbol_avatar.dart';

class OrderConfirmationScreen extends StatefulWidget {
  const OrderConfirmationScreen({super.key, required this.order});
  final Order order;

  @override
  State<OrderConfirmationScreen> createState() =>
      _OrderConfirmationScreenState();
}

class _OrderConfirmationScreenState extends State<OrderConfirmationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  // Staggered phases of one controller.
  late final Animation<double> _badge = _phase(0.00, 0.40, Curves.elasticOut);
  late final Animation<double> _tick = _phase(0.25, 0.55, Curves.easeOutCubic);
  late final Animation<double> _ripple = _phase(0.30, 0.85, Curves.easeOut);
  late final Animation<double> _headline = _phase(0.45, 0.70, Curves.easeOut);
  late final Animation<double> _receipt = _phase(0.58, 0.86, Curves.easeOut);
  late final Animation<double> _actions = _phase(0.80, 1.00, Curves.easeOut);

  bool _started = false;

  Animation<double> _phase(double begin, double end, Curve curve) =>
      CurvedAnimation(
        parent: _ctrl,
        curve: Interval(begin, end, curve: curve),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    HapticFeedback.mediumImpact();
    if (MediaQuery.of(context).disableAnimations) {
      _ctrl.value = 1; // respect "reduce motion"
    } else {
      _ctrl.forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).popUntil((r) => r.isFirst);

  void _viewHoldings() {
    homeTab.value = AppTab.holdings;
    _done();
  }

  Future<void> _copyId() async {
    await Clipboard.setData(ClipboardData(text: widget.order.id));
    if (!mounted) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Order ID copied'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final isBuy = o.side == OrderSide.buy;
    final inst = kInstrumentBySymbol[o.symbol]!;
    final sideColor = isBuy ? kUp : kDown;

    // Back gesture behaves like Done: never return to a stale ticket.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _done();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  children: [
                    Center(
                      child: _SuccessBadge(
                        badge: _badge,
                        tick: _tick,
                        ripple: _ripple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Reveal(
                      animation: _headline,
                      child: Column(
                        children: [
                          const Text(
                            'Order executed',
                            style: TextStyle(
                              color: kUp,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${isBuy ? 'Bought' : 'Sold'} ${o.qty} × ${o.symbol}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _CountUpAmount(
                            animation: _headline,
                            paise: o.value,
                            sign: isBuy ? '-' : '+',
                            color: isBuy
                                ? kDown
                                : kUp, // cash out is red, cash in is green
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isBuy
                                ? 'debited from wallet'
                                : 'credited to wallet',
                            style: const TextStyle(color: kMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _Reveal(
                      animation: _receipt,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  SymbolAvatar(o.symbol, size: 40),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          o.symbol,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          inst.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: kMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _Pill(
                                    label: isBuy ? 'BUY' : 'SELL',
                                    color: sideColor,
                                  ),
                                ],
                              ),
                              const Divider(height: 28),
                              _row('Quantity', '${o.qty}'),
                              _row('Executed price', formatInr(o.price)),
                              _row('Total', formatInr(o.value), bold: true),
                              const Divider(height: 28),
                              _row('Time', formatDateTime(o.time)),
                              _row(
                                'Order ID',
                                o.id,
                                trailing: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: _copyId,
                                  child: const Padding(
                                    padding: EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.copy_rounded,
                                      size: 16,
                                      color: kMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Reveal(
                animation: _actions,
                offset: 24,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: kAccent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(56),
                        ),
                        onPressed: _done,
                        child: const Text('Done'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _viewHoldings,
                        icon: const Icon(Icons.pie_chart_outline_rounded),
                        label: const Text('View holdings'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          side: const BorderSide(color: kBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    bool bold = false,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: kMuted)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                fontSize: bold ? 16 : 14,
                fontFeatures: kTabular,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Fade + slight upward slide driven by one phase of the main controller.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.animation,
    required this.child,
    this.offset = 16,
  });
  final Animation<double> animation;
  final Widget child;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) => Opacity(
        opacity: animation.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - animation.value) * offset),
          child: child,
        ),
      ),
    );
  }
}

/// Amount that counts up from zero while the headline reveals.
class _CountUpAmount extends StatelessWidget {
  const _CountUpAmount({
    required this.animation,
    required this.paise,
    required this.sign,
    required this.color,
  });

  final Animation<double> animation;
  final Paise paise;
  final String sign;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final shown = (paise * animation.value.clamp(0.0, 1.0)).round();
        return Text(
          '$sign${formatInr(shown)}',
          style: TextStyle(
            color: color,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            fontFeatures: kTabular,
          ),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    ),
  );
}

/// Pop-in circle, expanding ripple rings and a check mark that draws itself.
class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge({
    required this.badge,
    required this.tick,
    required this.ripple,
  });

  final Animation<double> badge;
  final Animation<double> tick;
  final Animation<double> ripple;

  static const double _size = 88;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 136,
      height: 136,
      child: AnimatedBuilder(
        animation: Listenable.merge([badge, tick, ripple]),
        builder: (context, _) => CustomPaint(
          painter: _BadgePainter(
            badge: badge.value,
            tick: tick.value,
            ripple: ripple.value,
          ),
          size: const Size(136, 136),
        ),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  _BadgePainter({
    required this.badge,
    required this.tick,
    required this.ripple,
  });

  final double badge; // 0..1 (elastic, may overshoot)
  final double tick; // 0..1
  final double ripple; // 0..1

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const base = _SuccessBadge._size / 2;

    // Two expanding, fading rings.
    for (var i = 0; i < 2; i++) {
      final t = ((ripple - i * 0.18) / (1 - i * 0.18)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      canvas.drawCircle(
        c,
        base + t * 24,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - t)
          ..color = kUp.withValues(alpha: 0.45 * (1 - t)),
      );
    }

    // Filled badge with a soft glow.
    final r = base * badge.clamp(0.0, 1.2);
    canvas.drawCircle(
      c,
      r + 6,
      Paint()
        ..color = kUp.withValues(alpha: 0.18 * badge.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(c, r, Paint()..color = kUp);

    // Check mark that draws itself.
    if (tick > 0) {
      final s = base * 2;
      final origin = c - const Offset(base, base);
      final path = Path()
        ..moveTo(origin.dx + s * 0.28, origin.dy + s * 0.53)
        ..lineTo(origin.dx + s * 0.44, origin.dy + s * 0.69)
        ..lineTo(origin.dx + s * 0.74, origin.dy + s * 0.35);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * tick),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 7
          ..color = kBg,
      );
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.badge != badge || old.tick != tick || old.ripple != ripple;
}
