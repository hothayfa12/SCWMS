/// Generic paginated response matching Spring Boot `Store.page(...)`.
class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  factory PaginatedResult.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemParser,
  ) {
    final rawItems = json['items'];
    final items =
        rawItems is List
            ? rawItems
                .whereType<Map>()
                .map((e) => itemParser(Map<String, dynamic>.from(e)))
                .toList()
            : <T>[];
    return PaginatedResult<T>(
      items: items,
      page: _toInt(json['page']),
      size: _toInt(json['size'], fallback: 20),
      totalElements: _toInt(json['totalElements'], fallback: items.length),
      totalPages: _toInt(json['totalPages'], fallback: 1),
    );
  }

  static int _toInt(Object? v, {int fallback = 0}) {
    if (v is int) return v;
    return int.tryParse('${v ?? ''}') ?? fallback;
  }
}
