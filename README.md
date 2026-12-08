# Trading App (Flutter)

A simulated trading app with a mock market-data feed: Watchlists, Live Prices, Buy/Sell ticket and Holdings.

**Walkthrough video:** [Google Drive](https://drive.google.com/file/d/1_A72aiGu5TSG7lWUrVxWaIottwWUaLjG/view?usp=sharing) (iOS simulator: live feed under a 200 ticks/s stress test, watchlists, order validation, buy/sell, holdings, persistence).

## Run

```bash
flutter pub get && flutter run
```

Works on any Flutter stable target (iOS, Android, macOS, web). Tests: `flutter test`.

## Features

| Tab | What it does |
| --- | --- |
| **Markets** | Live LTP / change / change % for the 10 stocks with green/red flash on each tick and a live sparkline. The tune icon sets the tick rate (0.5–20 ticks/sec per stock; default 1, 5+ is stress level), toggles a frame-time performance overlay, and a counter shows measured ticks/sec. |
| **Watchlists** | Create / rename / delete multiple lists. Add via a searchable picker, drag the handle to reorder, swipe or tap ✕ to remove. Empty state included. Persisted. Tap a row to open the ticket. |
| **Holdings** | Aggregate invested / current value / P&L, per-row live P&L, sort by P&L (default, desc) / symbol / value (tap an active chip to flip direction). Tap a row to open the ticket. |
| **Orders** | Wallet balance (starts at ₹10,00,000), order history, and "Reset account". |
| **Ticket** | Opened from any row. Live LTP, live order value, inline validation, executes at LTP at the moment of submit, then a confirmation screen. |

## Architecture

```
lib/
  core/        money.dart (paise math + INR formatting), theme.dart
  data/
    feed/      market_feed.dart   – mock feed, the single source of prices
    models/    instrument, quote, order, holding, watchlist
    stores/    portfolio_store (wallet/holdings/orders), watchlist_store,
               order_validation (pure, shared by UI and store)
  features/    markets, watchlist, ticket, holdings, orders
  widgets/     FlashPrice, ChangeText, QuoteRow
```

State management is `provider` + `ChangeNotifier`; persistence is `shared_preferences` (JSON).

### Key decisions

- **Money is integer paise**, never `double`. Order value = `qty × ltp` in ints; cost basis is stored exactly (`invested`), average cost is derived (`invested / qty`), P&L = `value − invested`. Percentages are computed in integer basis points. Prices snap to the NSE ₹0.05 tick. No floating point drift anywhere user-visible.
- **Realtime under load:** the feed owns one `ValueNotifier<Quote>` per symbol. Each row/cell listens only to its own symbol, so a tick rebuilds just that cell (`FlashPrice` is additionally wrapped in a `RepaintBoundary`). Multiple ticks in one frame coalesce into a single rebuild by Flutter.
- **Row binding survives reorder/removal:** rows are keyed by symbol and bind by symbol, not by index. Two watchlists containing the same stock read the same notifier, so they always show identical prices. Removed rows are disposed and unsubscribe.
- **Holdings sort stays live without rebuilding the list:** the order is recomputed on a 500 ms throttle and the list only rebuilds when the order actually changes; per-row P&L updates come from each row's own listener. The summary listens to the held symbols' notifiers, so it always equals the sum of the rows.
- **Feed runs for the whole app lifetime**, so returning to a screen always shows current prices. It pauses while the app is backgrounded and resumes on return. Hidden tabs aren't built, so they do no tick work.
- **Sparklines repaint, never rebuild:** each one is a `CustomPainter` driven by its symbol's notifier over a 60-point ring buffer in the feed.
- **Ticket executes at the LTP at tap time**, re-validated against balance/holdings at that moment (`PortfolioStore.placeOrder` is the authoritative check, the UI uses the same pure validator for inline errors).
- **Edge cases:** fractional / negative / zero / non-numeric / oversized quantities, insufficient balance, overselling, corrupt persisted data (falls back to a clean state).

## Tests

`flutter test` (23 tests):

- **Unit:** money formatting/rounding, order validation, buy/sell/average-cost logic, persistence round-trips, feed invariants (tick size, circuit limits, per-symbol isolation), watchlist CRUD/reorder.
- **Widget:** a tick updates only the affected cell; rebinding a cell never shows a stale price; the ticket blocks zero / fractional / negative / over-balance / over-holding orders, tracks live LTP, executes at submit-time LTP, and accepts native-script digits (Hindi iOS keyboards); Holdings empty state, row lifecycle, and P&L-descending re-sort as prices move.

## Profiling

Run `flutter run --profile`, open the tune menu on Markets, pick **20/s** (200 ticks/s overall) and switch on **Performance overlay** to watch UI/raster frame times.

## Notes

- iOS numeric keyboards on Indian-locale devices type native digits (e.g. `५`). Quantity input normalises these to 0-9 so it works on any locale.
