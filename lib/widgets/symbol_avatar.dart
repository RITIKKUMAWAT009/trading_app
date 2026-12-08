import 'package:flutter/material.dart';

/// Round avatar with the symbol's initials on a stable, symbol-derived tint.
class SymbolAvatar extends StatelessWidget {
  const SymbolAvatar(this.symbol, {super.key, this.size = 40});
  final String symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hue = (symbol.codeUnits.fold<int>(7, (a, c) => a * 31 + c) % 360)
        .toDouble();
    final color = HSLColor.fromAHSL(1, hue, 0.55, 0.62).toColor();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        symbol.substring(0, symbol.length < 2 ? symbol.length : 2),
        style: TextStyle(
          color: color,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
