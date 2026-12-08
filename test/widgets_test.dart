import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/data/models/order.dart';
import 'package:trading_app/features/holdings/holdings_screen.dart';
import 'package:trading_app/features/ticket/order_confirmation_screen.dart';
import 'package:trading_app/features/ticket/ticket_screen.dart';
import 'package:trading_app/widgets/live_price.dart';

import 'helpers/harness.dart';

void main() {
  group('live price cells', () {
    testWidgets('a tick updates only the affected symbol', (tester) async {
      final h = await Harness.create();
      await tester.pumpWidget(
        h.wrap(
          const Scaffold(
            body: Column(
              children: [
                FlashPrice(symbol: 'TCS'),
                FlashPrice(symbol: 'INFY'),
              ],
            ),
          ),
        ),
      );

      final tcsBefore = formatInr(h.feed.latest('TCS').ltp);
      final infyBefore = formatInr(h.feed.latest('INFY').ltp);
      expect(find.text(tcsBefore), findsOneWidget);

      h.feed.tickOnce('TCS');
      await tester.pump();

      final tcsAfter = formatInr(h.feed.latest('TCS').ltp);
      expect(tcsAfter, isNot(tcsBefore));
      expect(find.text(tcsAfter), findsOneWidget);
      expect(find.text(tcsBefore), findsNothing);
      expect(find.text(infyBefore), findsOneWidget); // untouched
    });

    testWidgets(
      'rebinding to another symbol shows that symbol (no stale tick)',
      (tester) async {
        final h = await Harness.create();
        final symbol = ValueNotifier('TCS');
        await tester.pumpWidget(
          h.wrap(
            Scaffold(
              body: ValueListenableBuilder<String>(
                valueListenable: symbol,
                builder: (_, s, _) => FlashPrice(symbol: s),
              ),
            ),
          ),
        );
        symbol.value = 'ITC';
        await tester.pump();
        expect(find.text(formatInr(h.feed.latest('ITC').ltp)), findsOneWidget);
        expect(find.text(formatInr(h.feed.latest('TCS').ltp)), findsNothing);
      },
    );
  });

  group('ticket', () {
    Future<void> openTicket(
      WidgetTester tester,
      Harness h, {
      OrderSide side = OrderSide.buy,
    }) => tester.pumpWidget(
      h.wrap(TicketScreen(symbol: 'TCS', initialSide: side)),
    );

    Finder submit() => find.byType(FilledButton);
    bool enabled(WidgetTester t) =>
        t.widget<FilledButton>(submit()).onPressed != null;

    testWidgets('blocks zero, fractional, negative with inline errors', (
      tester,
    ) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      expect(enabled(tester), isFalse);

      for (final (input, error) in [
        ('0', 'at least 1'),
        ('2.5', 'whole number'),
        ('-3', 'negative'),
      ]) {
        await tester.enterText(find.byType(TextField), input);
        await tester.pump();
        expect(find.textContaining(error), findsOneWidget, reason: input);
        expect(enabled(tester), isFalse, reason: input);
      }
    });

    testWidgets('blocks buying beyond balance', (tester) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      await tester.enterText(find.byType(TextField), '100000');
      await tester.pump();
      expect(find.textContaining('Insufficient balance'), findsOneWidget);
      expect(enabled(tester), isFalse);
    });

    testWidgets('blocks selling more than held', (tester) async {
      final h = await Harness.create();
      await openTicket(tester, h, side: OrderSide.sell);
      await tester.enterText(find.byType(TextField), '1');
      await tester.pump();
      expect(find.textContaining("don't hold"), findsOneWidget);
      expect(enabled(tester), isFalse);
    });

    testWidgets('projected order value follows live LTP', (tester) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      await tester.enterText(find.byType(TextField), '10');
      await tester.pump();
      expect(
        find.text(formatInr(10 * h.feed.latest('TCS').ltp)),
        findsOneWidget,
      );

      h.feed.tickOnce('TCS');
      await tester.pump();
      expect(
        find.text(formatInr(10 * h.feed.latest('TCS').ltp)),
        findsOneWidget,
      );
    });

    testWidgets('buy executes at submit-time LTP and shows confirmation', (
      tester,
    ) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      await tester.enterText(find.byType(TextField), '3');
      await tester.pump();

      h.feed.tickOnce('TCS'); // price moves after typing, before submit
      final ltp = h.feed.latest('TCS').ltp;
      await tester.tap(submit());
      await tester.pumpAndSettle();

      expect(find.byType(OrderConfirmationScreen), findsOneWidget);
      expect(h.portfolio.balance, 100000000 - 3 * ltp);
      expect(h.portfolio.holdingOf('TCS')!.qty, 3);
      expect(h.portfolio.orders.single.price, ltp);
    });

    testWidgets('stepper and quick-add chips change the quantity', (
      tester,
    ) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      String qty() =>
          tester.widget<TextField>(find.byType(TextField)).controller!.text;

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(qty(), '1');

      await tester.tap(find.text('+10'));
      await tester.pump();
      expect(qty(), '11');

      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();
      expect(qty(), '10');

      // Stepping below 1 clears the field instead of going negative.
      for (var i = 0; i < 12; i++) {
        await tester.tap(find.byIcon(Icons.remove));
        await tester.pump();
      }
      expect(qty(), '');
      expect(enabled(tester), isFalse);
    });

    testWidgets('Max buys the most the balance allows, All sells the holding', (
      tester,
    ) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      final ltp = h.feed.latest('TCS').ltp;
      await tester.tap(find.text('Max'));
      await tester.pump();
      final max = h.portfolio.balance ~/ ltp;
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '$max',
      );
      expect(enabled(tester), isTrue);

      h.portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        qty: 4,
        ltp: ltp,
      );
      await tester.pumpWidget(
        h.wrap(
          TicketScreen(
            key: UniqueKey(),
            symbol: 'TCS',
            initialSide: OrderSide.sell,
          ),
        ),
      );
      await tester.tap(find.text('All'));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '4',
      );
      expect(find.textContaining('You own 4'), findsOneWidget);
    });

    testWidgets('accepts native-script (Hindi) digits', (tester) async {
      final h = await Harness.create();
      await openTicket(tester, h);
      await tester.enterText(find.byType(TextField), '५');
      await tester.pump();
      expect(find.text('5'), findsWidgets);
      expect(enabled(tester), isTrue);
    });
  });

  group('holdings', () {
    testWidgets(
      'empty state, then row + summary after a buy, removed on full sell',
      (tester) async {
        final h = await Harness.create();
        await tester.pumpWidget(h.wrap(const HoldingsScreen()));
        expect(find.text('No holdings yet'), findsOneWidget);

        h.portfolio.placeOrder(
          symbol: 'ITC',
          side: OrderSide.buy,
          qty: 10,
          ltp: h.feed.latest('ITC').ltp,
        );
        await tester.pump();
        expect(find.text('ITC'), findsOneWidget);
        expect(find.text('Total P&L'), findsOneWidget);

        h.portfolio.placeOrder(
          symbol: 'ITC',
          side: OrderSide.sell,
          qty: 10,
          ltp: h.feed.latest('ITC').ltp,
        );
        await tester.pump();
        expect(find.text('No holdings yet'), findsOneWidget);
      },
    );

    testWidgets('default sort is P&L descending and reorders as prices move', (
      tester,
    ) async {
      final h = await Harness.create();
      final tcs = h.feed.latest('TCS').ltp;
      final itc = h.feed.latest('ITC').ltp;
      h.portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        qty: 10,
        ltp: tcs,
      );
      h.portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        qty: 10,
        ltp: itc,
      );

      await tester.pumpWidget(h.wrap(const HoldingsScreen()));
      await tester.pump();

      double top(String s) => tester.getTopLeft(find.text(s)).dy;

      // Force a clear winner: ITC up, TCS down.
      for (var i = 0; i < 40; i++) {
        h.feed.tickOnce('ITC');
        h.feed.tickOnce('TCS');
      }
      final itcPnl = h.portfolio
          .holdingOf('ITC')!
          .pnl(h.feed.latest('ITC').ltp);
      final tcsPnl = h.portfolio
          .holdingOf('TCS')!
          .pnl(h.feed.latest('TCS').ltp);
      await tester.pump(const Duration(milliseconds: 600)); // throttled re-sort
      await tester.pump();

      final itcFirst = itcPnl >= tcsPnl;
      expect(top('ITC') < top('TCS'), itcFirst);
    });
  });
}
