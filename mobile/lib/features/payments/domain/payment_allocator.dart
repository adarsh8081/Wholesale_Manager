/// Pure FIFO payment allocation planner per `references/money-and-stock-rules.md`.
class OpenBillRef {
  const OpenBillRef({
    required this.billId,
    required this.billNo,
    required this.duePaise,
    required this.billDate,
  });

  final int billId;
  final String billNo;
  final int duePaise;
  final int billDate;
}

class PlannedAllocation {
  const PlannedAllocation({
    required this.billId,
    required this.billNo,
    required this.amountPaise,
  });

  final int billId;
  final String billNo;
  final int amountPaise;
}

class AllocationPlan {
  const AllocationPlan({
    required this.allocations,
    required this.unallocatedPaise,
  });

  final List<PlannedAllocation> allocations;
  final int unallocatedPaise;
}

/// Plans FIFO allocation across [openBillsOldestFirst], prioritizing [preferBillId] if provided.
AllocationPlan planAllocation(
  int amountPaise,
  List<OpenBillRef> openBillsOldestFirst, {
  int? preferBillId,
}) {
  if (amountPaise <= 0) {
    return const AllocationPlan(allocations: [], unallocatedPaise: 0);
  }

  final ordered = <OpenBillRef>[
    if (preferBillId != null)
      ...openBillsOldestFirst.where((b) => b.billId == preferBillId),
    ...openBillsOldestFirst.where((b) => b.billId != preferBillId),
  ];

  var remaining = amountPaise;
  final result = <PlannedAllocation>[];

  for (final bill in ordered) {
    if (remaining <= 0) break;
    if (bill.duePaise <= 0) continue;
    final alloc = remaining < bill.duePaise ? remaining : bill.duePaise;
    if (alloc > 0) {
      result.add(
        PlannedAllocation(
          billId: bill.billId,
          billNo: bill.billNo,
          amountPaise: alloc,
        ),
      );
      remaining -= alloc;
    }
  }

  return AllocationPlan(allocations: result, unallocatedPaise: remaining);
}
