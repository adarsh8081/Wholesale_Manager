import '../../../core/errors/app_exception.dart';
import '../../../core/utils/money.dart';

class BillLineInput {
  const BillLineInput({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.qtyMilli,
    required this.ratePaise,
    required this.costPaiseSnapshot,
    this.discountPaise = 0,
    this.taxBp = 0,
  });

  final int productId;
  final String productName;
  final String unit;
  final int qtyMilli;
  final int ratePaise;
  final int costPaiseSnapshot;
  final int discountPaise;
  final int taxBp;
}

class CalculatedLine {
  const CalculatedLine({
    required this.input,
    required this.grossPaise,
    required this.taxablePaise,
    required this.taxPaise,
    required this.lineTotalPaise,
    required this.costTotalPaise,
    required this.profitPaise,
  });

  final BillLineInput input;
  final int grossPaise;
  final int taxablePaise;
  final int taxPaise;
  final int lineTotalPaise;
  final int costTotalPaise;
  final int profitPaise;
}

class BillTotals {
  const BillTotals({
    required this.lines,
    required this.subtotalPaise,
    required this.billDiscountPaise,
    required this.taxPaise,
    required this.roundOffPaise,
    required this.totalPaise,
    required this.costTotalPaise,
    required this.profitPaise,
  });

  final List<CalculatedLine> lines;
  final int subtotalPaise;
  final int billDiscountPaise;
  final int taxPaise;
  final int roundOffPaise;
  final int totalPaise;
  final int costTotalPaise;
  final int profitPaise;
}

/// Pure integer-paise bill calculator per `references/money-and-stock-rules.md`.
class BillCalculator {
  const BillCalculator._();

  static BillTotals calculate(
    List<BillLineInput> inputs, {
    required bool gstEnabled,
    int billDiscountPaise = 0,
    bool roundOff = true,
  }) {
    if (inputs.isEmpty) {
      throw const AppException(
        'EMPTY_LINES',
        'Add at least one item to the bill',
      );
    }
    if (billDiscountPaise < 0) {
      throw const AppException(
        'INVALID_DISCOUNT',
        'Discount cannot be negative',
      );
    }

    final calculatedLines = <CalculatedLine>[];
    var subtotal = 0;
    var rawTaxSum = 0;
    var costSum = 0;

    for (final line in inputs) {
      if (line.qtyMilli <= 0) {
        throw AppException(
          'INVALID_QTY',
          'Quantity must be greater than zero for ${line.productName}',
        );
      }
      if (line.ratePaise < 0) {
        throw AppException(
          'INVALID_RATE',
          'Rate cannot be negative for ${line.productName}',
        );
      }
      if (line.discountPaise < 0) {
        throw AppException(
          'INVALID_LINE_DISCOUNT',
          'Line discount cannot be negative for ${line.productName}',
        );
      }

      final gross = mulRound(line.qtyMilli, line.ratePaise);
      if (line.discountPaise > gross) {
        throw AppException(
          'DISCOUNT_EXCEEDS_LINE',
          'Discount exceeds line amount for ${line.productName}',
        );
      }
      final taxable = gross - line.discountPaise;
      final tax = gstEnabled ? pct(taxable, line.taxBp) : 0;
      final lineTotal = taxable + tax;
      final costTotal = mulRound(line.qtyMilli, line.costPaiseSnapshot);
      final profit = taxable - costTotal;

      subtotal += taxable;
      rawTaxSum += tax;
      costSum += costTotal;

      calculatedLines.add(
        CalculatedLine(
          input: line,
          grossPaise: gross,
          taxablePaise: taxable,
          taxPaise: tax,
          lineTotalPaise: lineTotal,
          costTotalPaise: costTotal,
          profitPaise: profit,
        ),
      );
    }

    if (billDiscountPaise > subtotal) {
      throw const AppException(
        'DISCOUNT_EXCEEDS_SUBTOTAL',
        'Bill discount exceeds subtotal',
      );
    }

    final netTaxable = subtotal - billDiscountPaise;
    final totalTax = (gstEnabled && subtotal > 0 && billDiscountPaise > 0)
        ? ((BigInt.from(rawTaxSum) * BigInt.from(netTaxable) +
                      BigInt.from(subtotal ~/ 2)) ~/
                  BigInt.from(subtotal))
              .toInt()
        : rawTaxSum;

    final beforeRound = netTaxable + totalTax;
    final total = roundOff ? ((beforeRound + 50) ~/ 100) * 100 : beforeRound;
    final roundDelta = total - beforeRound;

    return BillTotals(
      lines: calculatedLines,
      subtotalPaise: subtotal,
      billDiscountPaise: billDiscountPaise,
      taxPaise: totalTax,
      roundOffPaise: roundDelta,
      totalPaise: total,
      costTotalPaise: costSum,
      profitPaise: netTaxable - costSum,
    );
  }
}
