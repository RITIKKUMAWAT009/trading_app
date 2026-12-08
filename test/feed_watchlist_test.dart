import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/data/feed/market_feed.dart';
import 'package:trading_app/data/models/instrument.dart';
import 'package:trading_app/data/stores/watchlist_store.dart';

void main() {
  test(
    'feed ticks only the requested symbol, on tick size, within circuit',
    () {
      final feed = MarketFeed(random: Random(1));
      final before = feed.latest('TCS').ltp;
      final others = {
        for (final i in kInstruments) i.symbol: feed.latest(i.symbol).seq,
      };
      for (var i = 0; i < 2000; i++) {
        feed.tickOnce('TCS');
        final q = feed.latest('TCS');
        expect(q.ltp % 5, 0);
        expect(q.ltp, inInclusiveRange(before * 0.9, before * 1.1));
      }
      expect(feed.latest('TCS').seq, greaterThan(0));
      for (final i in kInstruments.where((i) => i.symbol != 'TCS')) {
        expect(feed.latest(i.symbol).seq, others[i.symbol]);
      }
      feed.dispose();
    },
  );

  test('two watchlists share the same quote source', () {
    final feed = MarketFeed();
    expect(identical(feed.quote('INFY'), feed.quote('INFY')), isTrue);
    feed.dispose();
  });

  group('WatchlistStore', () {
    Future<(SharedPreferences, WatchlistStore)> make() async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      return (p, WatchlistStore(p));
    }

    test('create/rename/add/reorder/remove/delete and persistence', () async {
      final (prefs, s) = await make();
      final w = s.create('Banks');
      s.addSymbol(w.id, 'HDFCBANK');
      s.addSymbol(w.id, 'SBIN');
      s.addSymbol(w.id, 'AXISBANK');
      s.addSymbol(w.id, 'SBIN'); // duplicate ignored
      s.reorder(w.id, 0, 2); // onReorderItem semantics: HDFCBANK to index 2
      s.rename(w.id, 'Banking');
      s.removeSymbol(w.id, 'SBIN');

      final restored = WatchlistStore(prefs);
      final r = restored.lists.firstWhere((x) => x.id == w.id);
      expect(r.name, 'Banking');
      expect(r.symbols, ['AXISBANK', 'HDFCBANK']);

      restored.delete(w.id);
      expect(WatchlistStore(prefs).lists.any((x) => x.id == w.id), isFalse);
    });
  });
}
