import 'package:flutter/foundation.dart';

/// Immutable monetary value stored strictly as integer paise (₹1 = 100 paise).
@immutable
class Money implements Comparable<Money> {
  const Money(this.paise);

  static const Money zero = Money(0);

  final int paise;

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  Money operator -() => Money(-paise);

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Money && other.paise == paise);

  @override
  int get hashCode => paise.hashCode;

  /// Parses a rupee string (e.g. `"1,250.50"`) into integer paise without using `double`.
  static Money parse(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) {
      throw const FormatException('Enter an amount');
    }
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
    if (match == null) {
      throw const FormatException(
        'Enter a valid non-negative amount with at most 2 decimal places',
      );
    }
    final wholeStr = match.group(1)!;
    final fracStr = (match.group(2) ?? '').padRight(2, '0');
    final whole = int.parse(wholeStr);
    final frac = int.parse(fracStr);
    return Money(whole * 100 + frac);
  }

  /// Tries to parse [raw], returning `null` if invalid.
  static Money? tryParse(String raw) {
    try {
      return parse(raw);
    } on FormatException {
      return null;
    }
  }

  /// Formats as Indian rupee string with Indian grouping (e.g. `₹1,25,000.50`).
  String format({bool showDecimals = false, String symbol = '₹'}) {
    final isNeg = paise < 0;
    final absVal = paise.abs();
    final whole = absVal ~/ 100;
    final frac = absVal % 100;
    final groupedWhole = _formatIndianGrouping(whole);
    final sign = isNeg ? '-' : '';
    if (showDecimals || frac != 0) {
      return '$sign$symbol$groupedWhole.${frac.toString().padLeft(2, '0')}';
    }
    return '$sign$symbol$groupedWhole';
  }

  /// Formats plain editable decimal string without currency symbol or commas.
  String toPlainString() {
    final isNeg = paise < 0;
    final absVal = paise.abs();
    final whole = absVal ~/ 100;
    final frac = absVal % 100;
    final sign = isNeg ? '-' : '';
    if (frac == 0) return '$sign$whole';
    final fracStr = frac
        .toString()
        .padLeft(2, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '$sign$whole.$fracStr';
  }

  @override
  String toString() => format(showDecimals: true);
}

String _formatIndianGrouping(int number) {
  final s = number.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) {
    parts.insert(0, rest);
  }
  return '${parts.join(',')},$last3';
}

/// Computes `round_half_up(qtyMilli * ratePaise / 1000)` using exact integer math.
int mulRound(int qtyMilli, int ratePaise) {
  if (qtyMilli == 0 || ratePaise == 0) return 0;
  final product = BigInt.from(qtyMilli) * BigInt.from(ratePaise);
  if (product >= BigInt.zero) {
    return ((product + BigInt.from(500)) ~/ BigInt.from(1000)).toInt();
  }
  return -((-product + BigInt.from(500)) ~/ BigInt.from(1000)).toInt();
}

/// Computes `round_half_up(amountPaise * bp / 10000)` where [bp] is basis points (18% = 1800).
int pct(int amountPaise, int bp) {
  if (amountPaise == 0 || bp == 0) return 0;
  final product = BigInt.from(amountPaise) * BigInt.from(bp);
  if (product >= BigInt.zero) {
    return ((product + BigInt.from(5000)) ~/ BigInt.from(10000)).toInt();
  }
  return -((-product + BigInt.from(5000)) ~/ BigInt.from(10000)).toInt();
}
