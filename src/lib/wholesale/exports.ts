import { jsPDF } from "jspdf";
import {
  money,
  quantity,
  csv,
  balance,
  type BusinessState,
  type Bill,
  type Customer,
} from "./domain";
export function download(name: string, content: string, mime = "text/plain") {
  const url = URL.createObjectURL(new Blob([content], { type: mime }));
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
export function exportCsv(name: string, rows: Record<string, unknown>[]) {
  download(`${name}.csv`, "\ufeff" + csv(rows), "text/csv;charset=utf-8");
}
const pdfMoney = (v: number) => money(v, true).replace("₹", "Rs. ");
export function billPdf(s: BusinessState, b: Bill) {
  const doc = new jsPDF({ format: "a4" });
  const c = s.customers.find((c) => c.id === b.customer_id);
  doc.setFontSize(22);
  doc.text(s.settings.business_name, 18, 24);
  doc.setFontSize(10);
  doc.text(
    [
      s.settings.business_address,
      s.settings.business_phone,
      s.settings.gstin ? `GSTIN: ${s.settings.gstin}` : "",
    ].filter(Boolean),
    18,
    33,
  );
  doc.setFontSize(15);
  doc.text("INVOICE", 190, 24, { align: "right" });
  doc.setFontSize(10);
  doc.text([b.bill_no, b.bill_date, `Due: ${b.due_date || "On receipt"}`], 190, 33, {
    align: "right",
  });
  doc.line(18, 56, 192, 56);
  doc.text(["BILL TO", c?.shop_name || c?.name || "", c?.address || "", c?.phone || ""], 18, 65);
  let y = 92;
  doc.setFont("helvetica", "bold");
  doc.text("Item", 18, y);
  doc.text("Quantity", 108, y);
  doc.text("Rate", 148, y, { align: "right" });
  doc.text("Amount", 190, y, { align: "right" });
  doc.setFont("helvetica", "normal");
  for (const line of s.bill_items.filter((i) => i.bill_id === b.id)) {
    y += 12;
    if (y > 250) {
      doc.addPage();
      y = 25;
    }
    doc.text(line.product_name.slice(0, 40), 18, y);
    doc.text(`${quantity(line.qty_milli)} ${line.unit}`, 108, y);
    doc.text(pdfMoney(line.rate_paise), 148, y, { align: "right" });
    doc.text(pdfMoney(line.line_total_paise), 190, y, { align: "right" });
  }
  y += 15;
  if (y > 240) {
    doc.addPage();
    y = 25;
  }
  doc.line(18, y, 192, y);
  for (const [label, value] of [
    ["Subtotal", b.subtotal_paise],
    ["Discount", b.discount_paise],
    ["Tax", b.tax_paise],
    ["Total", b.total_paise],
    ["Paid", b.paid_paise],
    ["Balance due", b.total_paise - b.paid_paise],
  ] as const) {
    y += 9;
    doc.text(label, 125, y);
    doc.text(pdfMoney(value), 190, y, { align: "right" });
  }
  doc.setFontSize(9);
  doc.text(
    b.status === "CANCELLED" ? "CANCELLED INVOICE" : "Thank you for your business.",
    18,
    282,
  );
  doc.save(`${b.bill_no}.pdf`);
}
export function statementPdf(s: BusinessState, c: Customer) {
  const doc = new jsPDF();
  doc.setFontSize(20);
  doc.text(s.settings.business_name, 18, 23);
  doc.setFontSize(14);
  doc.text(`Statement: ${c.shop_name || c.name}`, 18, 37);
  doc.setFontSize(10);
  let y = 52;
  doc.text(`Opening balance: ${pdfMoney(c.opening_balance_paise)}`, 18, y);
  const entries = [
    ...s.bills
      .filter((b) => b.customer_id === c.id && b.status !== "CANCELLED")
      .map((b) => ({ date: b.bill_date, label: b.bill_no, amount: b.total_paise })),
    ...s.payments
      .filter((p) => p.customer_id === c.id && !p.is_void)
      .map((p) => ({ date: p.paid_on, label: `Payment (${p.mode})`, amount: -p.amount_paise })),
  ].sort((a, b) => a.date.localeCompare(b.date));
  for (const e of entries) {
    y += 10;
    if (y > 260) {
      doc.addPage();
      y = 25;
    }
    doc.text(e.date, 18, y);
    doc.text(e.label, 55, y);
    doc.text(pdfMoney(e.amount), 190, y, { align: "right" });
  }
  y += 17;
  doc.setFont("helvetica", "bold");
  doc.text(`Closing balance: ${pdfMoney(balance(s, c))}`, 18, y);
  doc.save(`${c.shop_name || c.name}-statement.pdf`);
}
