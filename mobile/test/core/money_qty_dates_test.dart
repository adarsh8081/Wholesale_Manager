import 'package:flutter_test/flutter_test.dart';
import 'package:wholesale_manager/core/utils/dates.dart';
import 'package:wholesale_manager/core/utils/money.dart';
import 'package:wholesale_manager/core/utils/qty.dart';

void main() {
  group('Money & Qty', () {
    test('parses rupees into integer paise and rejects >2 decimals', () {
      expect(Money.parse('1,250.50').paise, 125050);
      expect(Money.parse('0').paise, 0);
      expect(() => Money.parse('1.001'), throwsFormatException);
      expect(() => Money.parse('-5'), throwsFormatException);
      expect(() => Money.parse('abc'), throwsFormatException);
    });

    test('formats Indian grouping correctly', () {
      expect(const Money(12500050).format(), '₹1,25,000.50');
      expect(const Money(10080050).format(), '₹1,00,800.50');
      expect(const Money(0).format(), '₹0');
    });

    test('parses and formats fractional quantities in milli-units', () {
      expect(Qty.parse('1.5').milli, 1500);
      expect(Qty.parse('0.333').milli, 333);
      expect(const Qty(1500).format(unit: 'kg'), '1.5 kg');
      expect(() => Qty.parse('1.2345'), throwsFormatException);
    });

    test('executes spec vectors and half-up rounding accurately', () {
      expect(mulRound(1500, 25000), 37500); // 1.5 kg * ₹250 = ₹375.00
      expect(mulRound(333, 10000), 3330); // 333 g * ₹100 = ₹33.30
      expect(mulRound(1, 500), 1); // 0.5 paise rounds up
      expect(mulRound(1, 499), 0); // 0.499 paise rounds down
    });

    test('handles large values (10,000 kg * ₹10,000)', () {
      final qty = Qty.parse('10000').milli;
      final rate = Money.parse('10000').paise;
      expect(mulRound(qty, rate), 10000000000);
    });

    test('formats gap-free FY bill numbers across 31 Mar / 1 Apr boundary', () {
      expect(
        AppDates.formatBillNumber('INV', DateTime.utc(2026, 3, 31), 1),
        'INV-2025-26-0001',
      );
      expect(
        AppDates.formatBillNumber('INV', DateTime.utc(2026, 4, 1), 1),
        'INV-2026-27-0001',
      );
    });
  });
}
