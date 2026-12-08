/// All money is stored as an integer number of paise (1 rupee = 100 paise).
/// This avoids binary floating point drift entirely.
typedef Paise = int;

/// Integer division rounding half away from zero.
int divRound(int numerator, int denominator) {
  assert(denominator != 0);
  final negative = (numerator < 0) != (denominator < 0);
  final n = numerator.abs();
  final d = denominator.abs();
  final q = (n * 2 + d) ~/ (d * 2);
  return negative ? -q : q;
}

/// Ratio expressed in basis points (1 bp = 0.01%), rounded half away from zero.
int basisPoints(int numerator, int denominator) {
  if (denominator == 0) return 0;
  return divRound(numerator * 10000, denominator);
}

String _group(String digits) {
  // Indian grouping: last 3 digits, then groups of 2.
  if (digits.length <= 3) return digits;
  final head = digits.substring(0, digits.length - 3);
  final tail = digits.substring(digits.length - 3);
  final buf = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) buf.write(',');
    buf.write(head[i]);
  }
  return '$buf,$tail';
}

/// Formats paise as ₹1,23,456.78. [sign] forces a leading + for positives.
String formatInr(Paise paise, {bool sign = false, bool symbol = true}) {
  final neg = paise < 0;
  final abs = paise.abs();
  final rupees = _group((abs ~/ 100).toString());
  final frac = (abs % 100).toString().padLeft(2, '0');
  final prefix = neg ? '-' : (sign && paise > 0 ? '+' : '');
  return '$prefix${symbol ? '₹' : ''}$rupees.$frac';
}

/// Formats basis points as 1.23%.
String formatBp(int bp, {bool sign = false}) {
  final neg = bp < 0;
  final abs = bp.abs();
  final s = '${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}%';
  return '${neg ? '-' : (sign && bp > 0 ? '+' : '')}$s';
}
