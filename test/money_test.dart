import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';

void main() {
  test('formats with Indian grouping', () {
    expect(formatInr(0), '₹0.00');
    expect(formatInr(5), '₹0.05');
    expect(formatInr(123456789), '₹12,34,567.89');
    expect(formatInr(-100000000), '-₹10,00,000.00');
    expect(formatInr(250, sign: true), '+₹2.50');
  });

  test('basis points rounds half away from zero', () {
    expect(basisPoints(1, 3), 3333);
    expect(basisPoints(-1, 3), -3333);
    expect(formatBp(basisPoints(5, 200), sign: true), '+2.50%');
  });

  test('no floating point drift when summing', () {
    // 0.1 + 0.2 style: 10 paise + 20 paise is exactly 30 paise.
    expect(formatInr(10 + 20), '₹0.30');
    var total = 0;
    for (var i = 0; i < 1000; i++) {
      total += 10;
    }
    expect(formatInr(total), '₹100.00');
  });
}
