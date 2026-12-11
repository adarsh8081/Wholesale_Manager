import 'package:flutter_test/flutter_test.dart';
import 'package:wholesale_manager/features/payments/domain/payment_allocator.dart';

void main() {
  group('planAllocation', () {
    final bills = [
      const OpenBillRef(
        billId: 1,
        billNo: 'INV-1',
        duePaise: 10000000,
        billDate: 1,
      ),
      const OpenBillRef(
        billId: 2,
        billNo: 'INV-2',
        duePaise: 5000000,
        billDate: 2,
      ),
      const OpenBillRef(
        billId: 3,
        billNo: 'INV-3',
        duePaise: 2000000,
        billDate: 3,
      ),
    ];

    test('allocates 120k FIFO across 100k, 50k, 20k bills', () {
      final plan = planAllocation(12000000, bills);
      expect(plan.allocations.length, 2);
      expect(plan.allocations[0].billId, 1);
      expect(plan.allocations[0].amountPaise, 10000000);
      expect(plan.allocations[1].billId, 2);
      expect(plan.allocations[1].amountPaise, 2000000);
      expect(plan.unallocatedPaise, 0);
    });

    test('prioritizes preferred bill before FIFO', () {
      final plan = planAllocation(3000000, bills, preferBillId: 3);
      expect(plan.allocations[0].billId, 3);
      expect(plan.allocations[0].amountPaise, 2000000);
      expect(plan.allocations[1].billId, 1);
      expect(plan.allocations[1].amountPaise, 1000000);
    });

    test('returns unallocated remainder as advance credit', () {
      final plan = planAllocation(20000000, bills);
      expect(plan.unallocatedPaise, 3000000);
    });
  });
}
