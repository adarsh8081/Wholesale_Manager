import { describe, expect, it } from "vitest";
import {
  paise,
  milli,
  mulRound,
  allocate,
  billNumber,
  calculate,
  balance,
  overdue,
} from "@/lib/wholesale/domain";
import { sampleState } from "@/lib/wholesale/sample-state";
describe("wholesale business rules", () => {
  it("stores rupees as integer paise", () => {
    expect(paise("1,250.50")).toBe(125050);
    expect(() => paise("1.001")).toThrow();
  });
  it("stores fractional quantities as milli-units", () => expect(milli("1.5")).toBe(1500));
  it("bills 1.5kg at 250 rupees as 375 rupees", () => expect(mulRound(1500, 25000)).toBe(37500));
  it("bills 333g at 100 rupees per kg as 33.30 rupees", () =>
    expect(mulRound(333, 10000)).toBe(3330));
  it("rounds half a paise upwards", () => expect(mulRound(1, 500)).toBe(1));
  it("rejects discounts above line amounts", () =>
    expect(() =>
      calculate([{ qty_milli: 1000, rate_paise: 10000 }], 10001, false, false),
    ).toThrow());
  it("allocates 120000 rupees FIFO across 100000, 50000 and 20000 rupee bills", () =>
    expect(
      allocate(12000000, [
        { id: "1", due: 10000000 },
        { id: "2", due: 5000000 },
        { id: "3", due: 2000000 },
      ]),
    ).toEqual({
      allocations: [
        { id: "1", amount: 10000000 },
        { id: "2", amount: 2000000 },
      ],
      remaining: 0,
    }));
  it("starts a new sequence at the April financial year boundary", () => {
    expect(billNumber("INV", "2026-03-31", 1)).toBe("INV-2025-26-0001");
    expect(billNumber("INV", "2026-04-01", 1)).toBe("INV-2026-27-0001");
  });
  it("imports exact sample balances without claiming sales", () => {
    expect(sampleState.customers.reduce((n, c) => n + balance(sampleState, c), 0)).toBe(10080050);
    expect(sampleState.bills).toHaveLength(0);
  });
  it("counts opening balances as overdue", () => {
    const c = sampleState.customers[0];
    if (!c) throw new Error("Missing fixture");
    expect(overdue(sampleState, c, "2026-12-08")).toBe(1250000);
  });
});
