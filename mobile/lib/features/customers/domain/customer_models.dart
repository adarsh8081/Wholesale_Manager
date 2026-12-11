import '../../../core/db/app_database.dart';

/// 6-bucket ageing summary per `references/money-and-stock-rules.md`.
class AgeingSummary {
  const AgeingSummary({
    required this.currentNotDuePaise,
    required this.days1To7Paise,
    required this.days8To15Paise,
    required this.days16To30Paise,
    required this.days31To60Paise,
    required this.days60PlusPaise,
    required this.unpaidOpeningPaise,
  });

  final int currentNotDuePaise;
  final int days1To7Paise;
  final int days8To15Paise;
  final int days16To30Paise;
  final int days31To60Paise;
  final int days60PlusPaise;
  final int unpaidOpeningPaise;

  int get totalOverduePaise =>
      days1To7Paise +
      days8To15Paise +
      days16To30Paise +
      days31To60Paise +
      days60PlusPaise +
      unpaidOpeningPaise;

  int get total60PlusIncludingOpening => days60PlusPaise + unpaidOpeningPaise;
}

class CustomerSummary {
  const CustomerSummary({
    required this.customer,
    required this.balancePaise,
    required this.overduePaise,
    required this.ageing,
  });

  final Customer customer;
  final int balancePaise;
  final int overduePaise;
  final AgeingSummary ageing;
}

/// Pure helper computing customer ageing buckets & overdue amount from bills & unallocated payments.
AgeingSummary computeAgeing({
  required int openingBalancePaise,
  required List<Bill> activeBills,
  required int totalNonVoidPaymentsPaise,
  required int todayEpochMs,
}) {
  final totalBillPaid = activeBills.fold<int>(0, (sum, b) => sum + b.paidPaise);
  final unallocatedPayments = totalNonVoidPaymentsPaise - totalBillPaid;
  final remainingOpening = openingBalancePaise > 0
      ? (openingBalancePaise -
            (unallocatedPayments > 0 ? unallocatedPayments : 0))
      : 0;
  final clampedOpening = remainingOpening > 0 ? remainingOpening : 0;

  var current = 0;
  var d1To7 = 0;
  var d8To15 = 0;
  var d16To30 = 0;
  var d31To60 = 0;
  var d60Plus = 0;

  for (final bill in activeBills) {
    final due = bill.totalPaise - bill.paidPaise;
    if (due <= 0) continue;
    final refDate = bill.dueDate ?? bill.billDate;
    final daysOverdue = (todayEpochMs - refDate) ~/ Duration.millisecondsPerDay;
    if (daysOverdue <= 0) {
      current += due;
    } else if (daysOverdue <= 7) {
      d1To7 += due;
    } else if (daysOverdue <= 15) {
      d8To15 += due;
    } else if (daysOverdue <= 30) {
      d16To30 += due;
    } else if (daysOverdue <= 60) {
      d31To60 += due;
    } else {
      d60Plus += due;
    }
  }

  return AgeingSummary(
    currentNotDuePaise: current,
    days1To7Paise: d1To7,
    days8To15Paise: d8To15,
    days16To30Paise: d16To30,
    days31To60Paise: d31To60,
    days60PlusPaise: d60Plus,
    unpaidOpeningPaise: clampedOpening,
  );
}
