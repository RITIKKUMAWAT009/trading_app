class Watchlist {
  const Watchlist({
    required this.id,
    required this.name,
    this.symbols = const [],
  });

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
    id: id,
    name: name ?? this.name,
    symbols: symbols ?? this.symbols,
  );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  factory Watchlist.fromJson(Map<String, dynamic> j) => Watchlist(
    id: j['id'] as String,
    name: j['name'] as String,
    symbols: (j['symbols'] as List).cast<String>(),
  );
}
