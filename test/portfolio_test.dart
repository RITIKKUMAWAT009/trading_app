import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/data/stores/order_validation.dart';
import 'package:trading_app/data/stores/portfolio_store.dart';

Future<PortfolioStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return PortfolioStore(await SharedPreferences.getInstance());
}

void main() {
  group('validateOrder', () {
    OrderCheck check(
      String q, {
      OrderSide side = OrderSide.buy,
      int held = 0,
      int balance = 100000,
    }) => validateOrder(
      side: side,
      qtyText: q,
      ltp: 1000,
      balance: balance,
      heldQty: held,
    );

    test('accepts native-script digits (Hindi keyboard)', () {
      expect(check('५').qty, 5);
      expect(check('१२').qty, 12);
    });

    test('rejects fractional, negative, zero, junk', () {
      expect(check('2.5').error, isNotNull);
      expect(check('-3').error, isNotNull);
      expect(check('0').error, isNotNull);
      expect(check('abc').error, isNotNull);
      expect(check('').isEmpty, isTrue);
    });

    test('blocks buy above balance, sell above holding', () {
      expect(check('101').error, contains('Insufficient'));
      expect(check('100').isValid, isTrue);
      expect(
        check('5', side: OrderSide.sell, held: 4).error,
        contains('only 4'),
      );
      expect(check('4', side: OrderSide.sell, held: 4).isValid, isTrue);
    });
  });

  group('PortfolioStore', () {
    test('buy deducts balance and averages cost', () async {
      final s = await _store();
      s.placeOrder(symbol: 'TCS', side: OrderSide.buy, qty: 10, ltp: 400000);
      s.placeOrder(symbol: 'TCS', side: OrderSide.buy, qty: 10, ltp: 410000);
      expect(s.balance, PortfolioStore.startingBalance - 8100000);
      final h = s.holdingOf('TCS')!;
      expect(h.qty, 20);
      expect(h.avgCost, 405000);
    });

    test('sell credits balance, removes holding at zero', () async {
      final s = await _store();
      s.placeOrder(symbol: 'ITC', side: OrderSide.buy, qty: 5, ltp: 46830);
      s.placeOrder(symbol: 'ITC', side: OrderSide.sell, qty: 2, ltp: 47000);
      expect(s.holdingOf('ITC')!.qty, 3);
      s.placeOrder(symbol: 'ITC', side: OrderSide.sell, qty: 3, ltp: 47000);
      expect(s.holdingOf('ITC'), isNull);
      expect(s.orders.length, 3);
    });

    test('rejects overselling and overspending', () async {
      final s = await _store();
      expect(
        () =>
            s.placeOrder(symbol: 'ITC', side: OrderSide.sell, qty: 1, ltp: 100),
        throwsA(isA<OrderRejected>()),
      );
      expect(
        () => s.placeOrder(
          symbol: 'LT',
          side: OrderSide.buy,
          qty: 100000,
          ltp: 365075,
        ),
        throwsA(isA<OrderRejected>()),
      );
      expect(s.balance, PortfolioStore.startingBalance);
    });

    test('persists across restarts', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      PortfolioStore(prefs)
          .placeOrder(symbol: 'SBIN', side: OrderSide.buy, qty: 7, ltp: 81245);
      final restored = PortfolioStore(prefs);
      expect(restored.holdingOf('SBIN')!.qty, 7);
      expect(restored.orders.length, 1);
      expect(restored.balance, PortfolioStore.startingBalance - 7 * 81245);
    });
  });
}
