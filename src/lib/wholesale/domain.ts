export type JsonValue =
  string | number | boolean | null | JsonValue[] | { [key: string]: JsonValue };
export type RecordRow = { id: string; [key: string]: JsonValue };
export type Product = RecordRow & {
  name: string;
  brand: string;
  category: string;
  unit: string;
  purchase_price_paise: number;
  selling_price_paise: number;
  mrp_paise: number;
  stock_milli: number;
  reorder_level_milli: number;
  gst_rate_bp: number;
  is_active: boolean;
};
export type Customer = RecordRow & {
  name: string;
  shop_name: string;
  phone: string;
  address: string;
  area: string;
  gstin: string;
  opening_balance_paise: number;
  credit_limit_paise: number;
  is_active: boolean;
};
export type Bill = RecordRow & {
  customer_id: string;
  bill_no: string;
  bill_date: string;
  due_date: string | null;
  total_paise: number;
  subtotal_paise: number;
  discount_paise: number;
  tax_paise: number;
  paid_paise: number;
  status: string;
};
export type Payment = RecordRow & {
  customer_id: string;
  amount_paise: number;
  mode: string;
  paid_on: string;
  reference: string;
  is_void: boolean;
};
export type BillItem = RecordRow & {
  bill_id: string;
  product_id: string;
  product_name: string;
  unit: string;
  qty_milli: number;
  rate_paise: number;
  cost_paise: number;
  line_total_paise: number;
};
export type Settings = {
  business_name: string;
  business_address: string;
  business_phone: string;
  gstin: string;
  bill_prefix: string;
  gst_enabled: boolean;
  round_off: boolean;
  allow_negative_stock: boolean;
  language: string;
  [key: string]: JsonValue;
};
export type BusinessState = {
  profile?: import("./profile").AccountProfile | null;
  products: Product[];
  customers: Customer[];
  bills: Bill[];
  bill_items: BillItem[];
  payments: Payment[];
  suppliers: RecordRow[];
  purchases: RecordRow[];
  purchase_items: RecordRow[];
  stock_movements: RecordRow[];
  payment_allocations: RecordRow[];
  settings: Settings;
};
export const defaultSettings: Settings = {
  business_name: "Wholesale Manager",
  business_address: "",
  business_phone: "",
  gstin: "",
  bill_prefix: "INV",
  gst_enabled: false,
  round_off: true,
  allow_negative_stock: true,
  language: "en",
};
export function parseFixed(value: string, places: number): number {
  const cleaned = value.replaceAll(",", "").trim();
  if (!new RegExp(`^\\d+(?:\\.\\d{1,${places}})?$`).test(cleaned))
    throw new Error(`Enter a positive number with at most ${places} decimal places`);
  const [whole = "0", part = ""] = cleaned.split(".");
  const result = Number(whole) * 10 ** places + Number(part.padEnd(places, "0"));
  if (!Number.isSafeInteger(result)) throw new Error("Amount is too large");
  return result;
}
export const paise = (s: string) => parseFixed(s || "0", 2);
export const milli = (s: string) => parseFixed(s || "0", 3);
export function mulRound(q: number, r: number) {
  return Number((BigInt(q) * BigInt(r) + 500n) / 1000n);
}
export function fiscalYear(date: string) {
  const d = new Date(`${date}T00:00:00Z`);
  const y = d.getUTCFullYear() - (d.getUTCMonth() < 3 ? 1 : 0);
  return `${y}-${String(y + 1).slice(-2)}`;
}
export function billNumber(prefix: string, date: string, sequence: number) {
  return `${prefix}-${fiscalYear(date)}-${String(sequence).padStart(4, "0")}`;
}
export const money = (p: number, decimals = false) =>
  new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    minimumFractionDigits: decimals || p % 100 !== 0 ? 2 : 0,
    maximumFractionDigits: 2,
  }).format(p / 100);
export const quantity = (m: number) =>
  new Intl.NumberFormat("en-IN", { maximumFractionDigits: 3 }).format(m / 1000);
export function balance(s: BusinessState, c: Customer) {
  return (
    c.opening_balance_paise +
    s.bills
      .filter((b) => b.customer_id === c.id && b.status !== "CANCELLED")
      .reduce((n, b) => n + b.total_paise, 0) -
    s.payments
      .filter((p) => p.customer_id === c.id && !p.is_void)
      .reduce((n, p) => n + p.amount_paise, 0)
  );
}
export function allocate(amount: number, bills: { id: string; due: number }[]) {
  const allocations: { id: string; amount: number }[] = [];
  let remaining = amount;
  for (const b of bills) {
    const paid = Math.min(remaining, b.due);
    if (paid > 0) allocations.push({ id: b.id, amount: paid });
    remaining -= paid;
  }
  return { allocations, remaining };
}
export function calculate(
  lines: { qty_milli: number; rate_paise: number; tax_bp?: number }[],
  discount: number,
  gst: boolean,
  round: boolean,
) {
  const subtotal = lines.reduce((a, l) => a + mulRound(l.qty_milli, l.rate_paise), 0);
  if (discount < 0 || discount > subtotal) throw new Error("Discount exceeds subtotal");
  const rawTax = gst
    ? lines.reduce(
        (a, l) =>
          a +
          Number(
            (BigInt(mulRound(l.qty_milli, l.rate_paise)) * BigInt(l.tax_bp || 0) + 5000n) / 10000n,
          ),
        0,
      )
    : 0;
  const tax = subtotal
    ? Math.floor((rawTax * (subtotal - discount) + Math.floor(subtotal / 2)) / subtotal)
    : 0;
  const before = subtotal - discount + tax;
  const total = round ? Math.floor((before + 50) / 100) * 100 : before;
  return { subtotal, tax, total, discount, roundOff: total - before };
}
export function overdue(s: BusinessState, c: Customer, today: string) {
  return Math.max(
    0,
    c.opening_balance_paise +
      s.bills
        .filter(
          (b) =>
            b.customer_id === c.id &&
            b.status !== "CANCELLED" &&
            (b.due_date || b.bill_date) < today,
        )
        .reduce((a, b) => a + b.total_paise - b.paid_paise, 0) -
      Math.max(
        0,
        s.payments
          .filter((p) => p.customer_id === c.id && !p.is_void)
          .reduce((a, p) => a + p.amount_paise, 0) -
          s.bills
            .filter((b) => b.customer_id === c.id && b.status !== "CANCELLED")
            .reduce((a, b) => a + b.paid_paise, 0),
      ),
  );
}
export function ageing(s: BusinessState, c: Customer, today: string) {
  const buckets = [0, 0, 0, Math.max(0, c.opening_balance_paise)];
  for (const b of s.bills.filter((b) => b.customer_id === c.id && b.status !== "CANCELLED")) {
    const days = Math.floor((Date.parse(today) - Date.parse(b.due_date || b.bill_date)) / 86400000);
    const i = days <= 0 ? 0 : days <= 30 ? 1 : days <= 60 ? 2 : 3;
    buckets[i] = (buckets[i] || 0) + Math.max(0, b.total_paise - b.paid_paise);
  }
  return buckets;
}
export const today = () => new Date().toISOString().slice(0, 10);
export function csv(rows: Record<string, unknown>[]) {
  if (!rows.length) return "";
  const keys = Object.keys(rows[0] || {});
  const cell = (v: unknown) => `"${String(v ?? "").replaceAll('"', '""')}"`;
  return [keys.map(cell).join(","), ...rows.map((r) => keys.map((k) => cell(r[k])).join(","))].join(
    "\n",
  );
}
