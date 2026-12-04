import 'package:intl/intl.dart';

/// Formats money stored as integer paise into INR display strings.
///
/// Example: 12050 paise → "₹120.50"
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Converts paise to an INR string.
  static String format(int paise) {
    final rupees = paise / 100.0;
    return _inrFormat.format(rupees);
  }

  /// Converts paise to a plain number string without the currency symbol.
  static String formatPlain(int paise) {
    final rupees = paise / 100.0;
    return NumberFormat('#,##0.00', 'en_IN').format(rupees);
  }

  /// Parses a rupees string (e.g. "120.50") into integer paise.
  /// Returns null if the input is invalid or negative.
  static int? parse(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    final cleaned = input.trim().replaceAll(RegExp(r'[₹,\s]'), '');
    final value = double.tryParse(cleaned);
    if (value == null || value < 0) return null;
    return (value * 100).round();
  }
}
