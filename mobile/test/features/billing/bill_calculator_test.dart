import 'package:flutter_test/flutter_test.dart';
import 'package:wholesale_manager/core/errors/app_exception.dart';
import 'package:wholesale_manager/features/billing/domain/bill_calculator.dart';

void main() {
  group('BillCalculator', () {
    test('computes line discount + 12% GST spec vector accurately', () {
      final result = BillCalculator.calculate(
        const [
          BillLineInput(
            productId: 1,
            productName: 'Test Item',
            unit: 'pcs',
            qtyMilli: 3000,
            ratePaise: 99900,
            costPaiseSnapshot: 80000,
            discountPaise: 5000,
            taxBp: 1200,
          ),
        ],
        gstEnabled: true,
        roundOff: false,
      );
      expect(result.subtotalPaise, 294700);
      expect(result.taxPaise, 35364);
      expect(result.totalPaise, 330064);
      expect(result.profitPaise, 54700);
    });

    test('rejects line discount exceeding line gross', () {
      expect(
        () => BillCalculator.calculate(const [
          BillLineInput(
            productId: 1,
            productName: 'Test',
            unit: 'pcs',
            qtyMilli: 1000,
            ratePaise: 10000,
            costPaiseSnapshot: 8000,
            discountPaise: 10001,
          ),
        ], gstEnabled: false),
        throwsA(isA<AppException>()),
      );
    });

    test('rejects bill discount exceeding subtotal', () {
      expect(
        () => BillCalculator.calculate(
          const [
            BillLineInput(
              productId: 1,
              productName: 'Test',
              unit: 'pcs',
              qtyMilli: 1000,
              ratePaise: 10000,
              costPaiseSnapshot: 8000,
            ),
          ],
          gstEnabled: false,
          billDiscountPaise: 10001,
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('rounds total half-up to nearest rupee when roundOff is true', () {
      final up = BillCalculator.calculate(
        const [
          BillLineInput(
            productId: 1,
            productName: 'A',
            unit: 'pcs',
            qtyMilli: 1000,
            ratePaise: 10050,
            costPaiseSnapshot: 5000,
          ),
        ],
        gstEnabled: false,
        roundOff: true,
      );
      expect(up.totalPaise, 10100);
      expect(up.roundOffPaise, 50);

      final down = BillCalculator.calculate(
        const [
          BillLineInput(
            productId: 1,
            productName: 'A',
            unit: 'pcs',
            qtyMilli: 1000,
            ratePaise: 10049,
            costPaiseSnapshot: 5000,
          ),
        ],
        gstEnabled: false,
        roundOff: true,
      );
      expect(down.totalPaise, 10000);
      expect(down.roundOffPaise, -49);
    });
  });
}
