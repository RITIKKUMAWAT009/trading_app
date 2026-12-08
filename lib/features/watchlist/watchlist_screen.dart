import '../../core/theme.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/instrument.dart';
import '../../data/models/watchlist.dart';
import '../../data/stores/watchlist_store.dart';
import '../../widgets/quote_row.dart';
import '../../widgets/symbol_avatar.dart';
import '../ticket/open_ticket.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WatchlistStore>();
    final selected = store.selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlists'),
        actions: [
          IconButton(
            tooltip: 'New watchlist',
            icon: const Icon(Icons.playlist_add),
            onPressed: () =>
                _promptName(context, title: 'New watchlist').then((name) {
                  if (name != null) store.create(name);
                }),
          ),
          if (selected != null)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'rename') {
                  final name = await _promptName(
                    context,
                    title: 'Rename watchlist',
                    initial: selected.name,
                  );
                  if (name != null) store.rename(selected.id, name);
                } else if (v == 'delete') {
                  final ok = await _confirmDelete(context, selected.name);
                  if (ok == true) store.delete(selected.id);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
        ],
      ),
      body: selected == null
          ? const _EmptyState(
              icon: Icons.bookmarks_outlined,
              title: 'No watchlists yet',
              message: 'Create a watchlist to start tracking stocks.',
            )
          : Column(
              children: [
                _ListChips(store: store),
                Expanded(child: _WatchlistBody(list: selected)),
              ],
            ),
      floatingActionButton: selected == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showPicker(context, selected.id),
              icon: const Icon(Icons.add),
              label: const Text('Add stock'),
            ),
    );
  }
}

class _ListChips extends StatelessWidget {
  const _ListChips({required this.store});
  final WatchlistStore store;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: store.lists.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final w = store.lists[i];
          return ChoiceChip(
            label: Text('${w.name} (${w.symbols.length})'),
            selected: w.id == store.selected?.id,
            onSelected: (_) => store.select(w.id),
          );
        },
      ),
    );
  }
}

class _WatchlistBody extends StatelessWidget {
  const _WatchlistBody({required this.list});
  final Watchlist list;

  @override
  Widget build(BuildContext context) {
    if (list.symbols.isEmpty) {
      return const _EmptyState(
        icon: Icons.show_chart,
        title: 'This watchlist is empty',
        message: 'Tap “Add stock” to pick from the available stocks.',
      );
    }
    final store = context.read<WatchlistStore>();
    return ReorderableListView.builder(
      // Leave room for the FAB.
      padding: const EdgeInsets.only(bottom: 88),
      buildDefaultDragHandles: false,
      itemCount: list.symbols.length,
      onReorderItem: (o, n) => store.reorder(list.id, o, n),
      itemBuilder: (context, index) {
        final symbol = list.symbols[index];
        // Key by symbol: price binding follows the stock, never the row index.
        return Dismissible(
          key: ValueKey('${list.id}/$symbol'),
          direction: DismissDirection.endToStart,
          background: Container(
            color: kDown,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (_) => store.removeSymbol(list.id, symbol),
          child: QuoteRow(
            symbol: symbol,
            showSparkline: false,
            onTap: () => openTicket(context, symbol),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => store.removeSymbol(list.id, symbol),
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.drag_handle, color: kMuted),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: kMuted),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _promptName(
  BuildContext context, {
  required String title,
  String initial = '',
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      String? error;
      return StatefulBuilder(
        builder: (ctx, setState) {
          void submit() {
            final v = ctrl.text.trim();
            if (v.isEmpty) {
              setState(() => error = 'Name cannot be empty');
              return;
            }
            Navigator.pop(ctx, v);
          }

          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              maxLength: 24,
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                hintText: 'Watchlist name',
                errorText: error,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(onPressed: submit, child: const Text('Save')),
            ],
          );
        },
      );
    },
  );
}

Future<bool?> _confirmDelete(BuildContext context, String name) =>
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete watchlist?'),
        content: Text('“$name” and its stocks will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

void _showPicker(BuildContext context, String listId) {
  final store = context.read<WatchlistStore>();
  var query = '';
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => ChangeNotifierProvider<WatchlistStore>.value(
      value: store,
      child: Consumer<WatchlistStore>(
        builder: (ctx, store, _) => StatefulBuilder(
          builder: (ctx, setSheet) {
            final list = store.lists.firstWhere((w) => w.id == listId);
            final q = query.trim().toLowerCase();
            final matches = [
              for (final i in kInstruments)
                if (q.isEmpty ||
                    i.symbol.toLowerCase().contains(q) ||
                    i.name.toLowerCase().contains(q))
                  i,
            ];
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Add stocks',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: TextField(
                        onChanged: (v) => setSheet(() => query = v),
                        decoration: const InputDecoration(
                          hintText: 'Search stocks',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                      ),
                    ),
                    Flexible(
                      child: matches.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(32),
                              child: Text(
                                'No matching stocks',
                                style: TextStyle(color: kMuted),
                              ),
                            )
                          : ListView(
                              shrinkWrap: true,
                              children: [
                                for (final i in matches)
                                  ListTile(
                                    leading: SymbolAvatar(i.symbol, size: 36),
                                    title: Text(i.symbol),
                                    subtitle: Text(i.name),
                                    trailing: list.symbols.contains(i.symbol)
                                        ? const Icon(
                                            Icons.check_circle,
                                            color: kUp,
                                          )
                                        : const Icon(Icons.add_circle_outline),
                                    onTap: () => list.symbols.contains(i.symbol)
                                        ? store.removeSymbol(listId, i.symbol)
                                        : store.addSymbol(listId, i.symbol),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
