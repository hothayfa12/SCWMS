import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Client-side table row density preference (clearly labeled separately from
/// MongoDB-persisted theme & pageSize preferences).
enum TableDensity {
  comfortable('Comfortable'),
  compact('Compact');

  const TableDensity(this.label);
  final String label;
}

final tableDensityProvider = StateProvider<TableDensity>(
  (_) => TableDensity.comfortable,
);
