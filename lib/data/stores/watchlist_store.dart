import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/watchlist.dart';

/// Multiple user watchlists, persisted to local storage.
class WatchlistStore extends ChangeNotifier {
  WatchlistStore(this._prefs) {
    _load();
  }

  static const _key = 'watchlists_v1';

  final SharedPreferences _prefs;
  List<Watchlist> _lists = [];
  String? _selectedId;
  int _seq = 0;

  List<Watchlist> get lists => List.unmodifiable(_lists);

  Watchlist? get selected {
    if (_lists.isEmpty) return null;
    return _lists.firstWhere(
      (w) => w.id == _selectedId,
      orElse: () => _lists.first,
    );
  }

  void select(String id) {
    _selectedId = id;
    notifyListeners();
  }

  Watchlist create(String name) {
    final w = Watchlist(
      id: 'wl${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      name: name.trim(),
    );
    _lists = [..._lists, w];
    _selectedId = w.id;
    _changed();
    return w;
  }

  void rename(String id, String name) {
    _update(id, (w) => w.copyWith(name: name.trim()));
  }

  void delete(String id) {
    _lists = _lists.where((w) => w.id != id).toList();
    if (_selectedId == id) {
      _selectedId = _lists.isEmpty ? null : _lists.first.id;
    }
    _changed();
  }

  void addSymbol(String id, String symbol) {
    _update(
      id,
      (w) => w.symbols.contains(symbol)
          ? w
          : w.copyWith(symbols: [...w.symbols, symbol]),
    );
  }

  void removeSymbol(String id, String symbol) {
    _update(
      id,
      (w) => w.copyWith(symbols: w.symbols.where((s) => s != symbol).toList()),
    );
  }

  /// [newIndex] is already adjusted for the removed item (onReorderItem).
  void reorder(String id, int oldIndex, int newIndex) {
    _update(id, (w) {
      final s = [...w.symbols];
      s.insert(newIndex, s.removeAt(oldIndex));
      return w.copyWith(symbols: s);
    });
  }

  void _update(String id, Watchlist Function(Watchlist) fn) {
    _lists = [for (final w in _lists) w.id == id ? fn(w) : w];
    _changed();
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) {
      // First launch: seed one starter list.
      _lists = [
        const Watchlist(
          id: 'wl-default',
          name: 'Favourites',
          symbols: ['RELIANCE', 'TCS', 'INFY'],
        ),
      ];
      _save();
      return;
    }
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _lists = (j['lists'] as List)
          .map((e) => Watchlist.fromJson(e as Map<String, dynamic>))
          .toList();
      _selectedId = j['selected'] as String?;
    } catch (e) {
      debugPrint('WatchlistStore: failed to restore state ($e)');
      _lists = [];
    }
  }

  void _save() {
    _prefs.setString(
      _key,
      jsonEncode({
        'selected': _selectedId,
        'lists': _lists.map((w) => w.toJson()).toList(),
      }),
    );
  }
}
