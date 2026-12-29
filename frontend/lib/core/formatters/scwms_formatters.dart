import 'package:intl/intl.dart';

/// Display formatters matching backend numeric precision rules:
/// - Money: scale 4 (display 2 decimals by default for USD)
/// - Quantity: scale 3 (trim trailing zeros)
/// - FX rate: up to 10 decimals
class ScwmsFormatters {
  const ScwmsFormatters._();

  static final NumberFormat _currencyWhole = NumberFormat.currency(
    locale: 'en_US',
    symbol: '\$',
    decimalDigits: 0,
  );

  static final NumberFormat _currencyTwo = NumberFormat.currency(
    locale: 'en_US',
    symbol: '\$',
    decimalDigits: 2,
  );

  static final NumberFormat _intFormat = NumberFormat.decimalPattern('en_US');

  static String currency(Object? value, {bool showDecimals = true}) {
    final parsed = _toDouble(value);
    if (parsed == null) return '\$0.00';
    return showDecimals
        ? _currencyTwo.format(parsed)
        : _currencyWhole.format(parsed);
  }

  static String quantity(Object? value) {
    final parsed = _toDouble(value);
    if (parsed == null) return '0';
    if (parsed == parsed.truncateToDouble()) {
      return _intFormat.format(parsed.toInt());
    }
    return parsed.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String dateOnly(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return DateFormat('yyyy-MM-dd').format(parsed.toLocal());
  }

  static String dateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return DateFormat('yyyy-MM-dd HH:mm').format(parsed.toLocal());
  }

  static String initials(String fullName) {
    final parts =
        fullName
            .trim()
            .split(RegExp(r'\s+'))
            .where((e) => e.isNotEmpty)
            .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static double? _toDouble(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
