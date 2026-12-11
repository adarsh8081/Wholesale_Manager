import 'package:intl/intl.dart';

/// Indian Financial Year utilities (1 Apr – 31 Mar) and date formatting helpers.
class AppDates {
  AppDates._();

  static final DateFormat _displayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _shortFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');

  /// Returns the Indian financial year code (e.g. `2026-27`) for the calendar date [date].
  static String fiscalYear(DateTime date) {
    final startYear = date.month >= 4 ? date.year : date.year - 1;
    final endSuffix = ((startYear + 1) % 100).toString().padLeft(2, '0');
    return '$startYear-$endSuffix';
  }

  /// Formats a gap-free bill number: `PREFIX-YYYY-YY-0001`.
  static String formatBillNumber(String prefix, DateTime date, int sequence) {
    final cleanPrefix = prefix.trim().isEmpty ? 'INV' : prefix.trim();
    final fy = fiscalYear(date);
    final seq = sequence.toString().padLeft(4, '0');
    return '$cleanPrefix-$fy-$seq';
  }

  /// Converts a local calendar date to UTC midnight epoch milliseconds.
  static int toUtcDayEpochMs(DateTime date) {
    return DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch;
  }

  /// Converts UTC epoch ms back to local [DateTime] preserving calendar Y/M/D.
  static DateTime fromEpochMs(int epochMs) {
    final utc = DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);
    return DateTime(utc.year, utc.month, utc.day);
  }

  /// Formats [epochMs] as `dd MMM yyyy`.
  static String formatDisplayEpoch(int epochMs) {
    return _displayFormat.format(fromEpochMs(epochMs));
  }

  /// Formats [date] as `dd MMM yyyy`.
  static String formatDisplay(DateTime date) => _displayFormat.format(date);

  /// Formats [epochMs] as `dd/MM/yyyy`.
  static String formatShortEpoch(int epochMs) {
    return _shortFormat.format(fromEpochMs(epochMs));
  }

  /// Formats [date] as `yyyy-MM-dd`.
  static String formatIsoDate(DateTime date) => _isoDateFormat.format(date);
}
