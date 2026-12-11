import 'package:flutter/foundation.dart';

/// Immutable quantity stored strictly as integer milli-units (1.5 kg = 1500).
@immutable
class Qty implements Comparable<Qty> {
  const Qty(this.milli);

  static const Qty zero = Qty(0);

  final int milli;

  Qty operator +(Qty other) => Qty(milli + other.milli);
  Qty operator -(Qty other) => Qty(milli - other.milli);
  Qty operator -() => Qty(-milli);

  bool operator <(Qty other) => milli < other.milli;
  bool operator <=(Qty other) => milli <= other.milli;
  bool operator >(Qty other) => milli > other.milli;
  bool operator >=(Qty other) => milli >= other.milli;

  @override
  int compareTo(Qty other) => milli.compareTo(other.milli);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Qty && other.milli == milli);

  @override
  int get hashCode => milli.hashCode;

  /// Parses a quantity string (e.g. `"1.5"` or `"0.333"`) into milli-units without `double`.
  static Qty parse(String raw, {bool allowNegative = false}) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) {
      throw const FormatException('Enter a quantity');
    }
    final isNeg = cleaned.startsWith('-');
    if (isNeg && !allowNegative) {
      throw const FormatException('Quantity cannot be negative');
    }
    final unsigned = isNeg ? cleaned.substring(1) : cleaned;
    final match = RegExp(r'^(\d+)(?:\.(\d{1,3}))?$').firstMatch(unsigned);
    if (match == null) {
      throw const FormatException(
        'Enter a valid quantity with at most 3 decimal places',
      );
    }
    final whole = int.parse(match.group(1)!);
    final frac = int.parse((match.group(2) ?? '').padRight(3, '0'));
    final value = whole * 1000 + frac;
    return Qty(isNeg ? -value : value);
  }

  /// Tries to parse [raw], returning `null` if invalid.
  static Qty? tryParse(String raw, {bool allowNegative = false}) {
    try {
      return parse(raw, allowNegative: allowNegative);
    } on FormatException {
      return null;
    }
  }

  /// Formats milli-units as clean decimal text (e.g. `1500` -> `1.5`, `333` -> `0.333`).
  String format({String? unit}) {
    final isNeg = milli < 0;
    final absVal = milli.abs();
    final whole = absVal ~/ 1000;
    final frac = absVal % 1000;
    final sign = isNeg ? '-' : '';
    final numStr = frac == 0
        ? '$sign$whole'
        : '$sign$whole.${frac.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '')}';
    return unit == null || unit.isEmpty ? numStr : '$numStr $unit';
  }

  @override
  String toString() => format();
}
