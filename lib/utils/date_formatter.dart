import 'package:intl/intl.dart';

/// Formats ISO8601 date strings for display and back.
class DateFormatter {
  DateFormatter._();

  static final DateFormat _displayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _shortDisplayFormat = DateFormat('dd MMM');
  static final DateFormat _isoInputFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _longFormat = DateFormat('EEEE, d MMMM');

  /// Formats an ISO8601 date string (yyyy-MM-dd) to "dd MMM yyyy".
  static String display(String isoDate) {
    try {
      return _displayFormat.format(_isoInputFormat.parse(isoDate));
    } catch (_) {
      return isoDate;
    }
  }

  /// Formats an ISO8601 date string to "dd MMM" (short form).
  static String short(String isoDate) {
    try {
      return _shortDisplayFormat.format(_isoInputFormat.parse(isoDate));
    } catch (_) {
      return isoDate;
    }
  }

  /// Formats a date as "Tuesday, 2 December" for the dashboard header.
  static String longDate(DateTime date) => _longFormat.format(date);

  /// Converts a [DateTime] to the stored ISO8601 date format (yyyy-MM-dd).
  static String iso(DateTime date) =>
      '${date.year}-${_twoDigit(date.month)}-${_twoDigit(date.day)}';

  /// Today's date as an ISO8601 string (yyyy-MM-dd).
  static String todayIso() => iso(DateTime.now());

  static String _twoDigit(int n) => n.toString().padLeft(2, '0');
}
