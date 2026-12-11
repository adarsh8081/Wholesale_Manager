import { useState } from "react";
import { Link } from "@tanstack/react-router";
import { Plus, Trash2, Save, Download, Receipt, Check, Search, Wallet } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import {
  money,
  quantity,
  paise,
  milli,
  calculate,
  mulRound,
  today,
  balance,
  allocate,
  type Bill,
  type Product,
} from "@/lib/wholesale/domain";
import { billPdf, exportCsv } from "@/lib/wholesale/exports";
import { useBusiness } from "./context";
import { Modal, Empty, SearchBox, Status } from "./shared";
type DraftLine = { product_id: string; qty: string; rate: string };
export function NewBill({ purchase = false }: { purchase?: boolean }) {
  const { s, live, busy, action } = useBusiness();
  const [customer, setCustomer] = useState("");
  const [supplier, setSupplier] = useState("");
  const [date, setDate] = useState(today());
  const [due, setDue] = useState(new Date(Date.now() + 7 * 86400000).toISOString().slice(0, 10));
  const [lines, setLines] = useState<DraftLine[]>([]);
  const [search, setSearch] = useState("");
  const [discount, setDiscount] = useState("0");
  const [paid, setPaid] = useState("0");
  const [mode, setMode] = useState("CASH");
  const [notes, setNotes] = useState("");
  const [invoice, setInvoice] = useState("");
  const [saved, setSaved] = useState<string | null>(null);
  const add = (p: Product) => {
    const existing = lines.find((l) => l.product_id === p.id);
    if (existing)
      setLines(lines.map((l) => (l === existing ? { ...l, qty: String(Number(l.qty) + 1) } : l)));
    else
      setLines([
        ...lines,
        {
          product_id: p.id,
          qty: "1",
          rate: String((purchase ? p.purchase_price_paise : p.selling_price_paise) / 100),
        },
      ]);
    setSearch("");
  };
  const update = (id: string, key: "qty" | "rate", value: string) =>
    setLines(lines.map((l) => (l.product_id === id ? { ...l, [key]: value } : l)));
  let error = "";
  let parsed: { product_id: string; qty_milli: number; rate_paise: number; tax_bp: number }[] = [];
  let totals = { subtotal: 0, tax: 0, total: 0, discount: 0, roundOff: 0 };
  try {
    parsed = lines.map((l) => ({
      product_id: l.product_id,
      qty_milli: milli(l.qty),
      rate_paise: paise(l.rate),
      tax_bp: s.products.find((p) => p.id === l.product_id)?.gst_rate_bp || 0,
    }));
    totals = calculate(
      parsed,
      purchase ? 0 : paise(discount),
      !purchase && s.settings.gst_enabled,
      !purchase && s.settings.round_off,
    );
  } catch (e) {
    error = e instanceof Error ? e.message : "Invalid amount";
  }
  const negatives = parsed.filter(
    (l) => l.qty_milli > (s.products.find((p) => p.id === l.product_id)?.stock_milli || 0),
  );
  const save = async () => {
    if (error) {
      toast.error(error);
      return;
    }
    if (!lines.length || (!purchase && !customer)) {
      toast.error("Choose a customer and add at least one item");
      return;
    }
    try {
      if (paise(paid) > totals.total) {
        toast.error("Payment exceeds total");
        return;
      }
      if (
        !purchase &&
        negatives.length &&
        !confirm(`${negatives.length} item(s) will have negative stock. Save anyway?`)
      )
        return;
      const result = await action(
        purchase ? "purchase" : "bill",
        purchase
          ? {
              supplier_id: supplier || null,
              invoice_no: invoice,
              purchase_date: date,
              paid_paise: paise(paid),
              lines: parsed.map((l) => ({
                product_id: l.product_id,
                qty_milli: l.qty_milli,
                cost_paise: l.rate_paise,
              })),
            }
          : {
              customer_id: customer,
              bill_date: date,
              due_date: due,
              discount_paise: paise(discount),
              initial_payment_paise: paise(paid),
              mode,
              notes,
              lines: parsed,
            },
      );
      if (result && typeof result === "object" && "id" in result) {
        setSaved(String(result.id));
        setLines([]);
      }
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Check entries");
    }
  };
  if (saved) {
    const b = s.bills.find((b) => b.id === saved);
    return (
      <>
        <div className="page-heading">
          <div>
            <div className="eyebrow">Saved successfully</div>
            <h1>{purchase ? "Purchase recorded" : "Bill created"}</h1>
            <p>{b?.bill_no || "Your stock and balances have been updated."}</p>
          </div>
        </div>
        <div className="inventory-band">
          <Check />
          <div>
            <strong>{purchase ? "Stock received" : "Invoice saved"}</strong>
            <p>
              {purchase
                ? "Product costs and inventory updated."
                : "Stock deducted and customer balance updated."}
            </p>
          </div>
        </div>
        <div className="flex gap-3 mt-6">
          {b && (
            <Button onClick={() => billPdf(s, b)}>
              <Download />
              Download PDF
            </Button>
          )}
          <Button
            variant="outline"
            onClick={() => {
              setSaved(null);
              setCustomer("");
              setPaid("0");
            }}
          >
            Create another {purchase ? "purchase" : "bill"}
          </Button>
          <Button variant="outline" asChild>
            <Link
              to={
                live
                  ? purchase
                    ? "/app/purchases"
                    : "/app/bills"
                  : purchase
                    ? "/purchases"
                    : "/bills"
              }
            >
              View all
            </Link>
          </Button>
        </div>
      </>
    );
  }
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">{purchase ? "Restock your shelves" : "A new sale"}</div>
          <h1>{purchase ? "New purchase" : "New bill"}</h1>
          <p>
            {purchase
              ? "Record incoming stock from your supplier."
              : "Good business starts with a clear bill."}
          </p>
        </div>
        <span className="demo-badge">
          {s.settings.bill_prefix} · {date}
        </span>
      </div>
      <div className="bill-layout">
        <div>
          <section className="form-section">
            <h2>{purchase ? "Supplier & purchase" : "Customer & dates"}</h2>
            <div className="form-grid">
              <label className="full">
                {purchase ? "Supplier" : "Customer"}
                <select
                  aria-label={purchase ? "Supplier" : "Customer"}
                  value={purchase ? supplier : customer}
                  onChange={(e) =>
                    purchase ? setSupplier(e.target.value) : setCustomer(e.target.value)
                  }
                >
                  <option value="">
                    {purchase ? "Select supplier (optional)" : "Select customer"}
                  </option>
                  {purchase
                    ? s.suppliers.map((c) => (
                        <option value={c.id} key={c.id}>
                          {String(c["name"])}
                        </option>
                      ))
                    : s.customers
                        .filter((c) => c.is_active)
                        .map((c) => (
                          <option key={c.id} value={c.id}>
                            {c.shop_name || c.name} · {c.name}
                          </option>
                        ))}
                </select>
              </label>
              <label>
                {purchase ? "Purchase date" : "Bill date"}
                <input type="date" value={date} onChange={(e) => setDate(e.target.value)} />
              </label>
              {purchase ? (
                <label>
                  Supplier invoice number
                  <input value={invoice} onChange={(e) => setInvoice(e.target.value)} />
                </label>
              ) : (
                <label>
                  Due date
                  <input type="date" value={due} onChange={(e) => setDue(e.target.value)} />
                </label>
              )}
            </div>
          </section>
          <section className="form-section">
            <div className="section-heading">
              <h2>Items</h2>
              <small>{lines.length} items</small>
            </div>
            <div className="search search-wide mb-4">
              <Search />
              <input
                aria-label="Search products to add"
                placeholder="Search a product to add to the bill..."
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
            </div>
            {search && (
              <div className="table-wrap mb-4">
                {s.products
                  .filter(
                    (p) =>
                      p.is_active &&
                      `${p.name} ${p.brand}`.toLowerCase().includes(search.toLowerCase()),
                  )
                  .slice(0, 10)
                  .map((p) => (
                    <Button
                      key={p.id}
                      variant="ghost"
                      className="w-full justify-between"
                      onClick={() => add(p)}
                    >
                      <span>{p.name}</span>
                      <span>
                        {money(purchase ? p.purchase_price_paise : p.selling_price_paise)} <Plus />
                      </span>
                    </Button>
                  ))}
              </div>
            )}
            <div className="table-wrap">
              <table className="data-table line-table">
                <thead>
                  <tr>
                    <th>Product</th>
                    <th>Quantity</th>
                    <th>Rate (₹)</th>
                    <th>Amount</th>
                    <th />
                  </tr>
                </thead>
                <tbody>
                  {lines.map((l) => {
                    const p = s.products.find((p) => p.id === l.product_id);
                    return (
                      <tr key={l.product_id}>
                        <td>
                          <strong>{p?.name}</strong>
                          <small>{p ? `${quantity(p.stock_milli)} ${p.unit} available` : ""}</small>
                        </td>
                        <td>
                          <input
                            aria-label={`Quantity for ${p?.name}`}
                            inputMode="decimal"
                            value={l.qty}
                            onChange={(e) => update(l.product_id, "qty", e.target.value)}
                          />
                        </td>
                        <td>
                          <input
                            aria-label={`Rate for ${p?.name}`}
                            inputMode="decimal"
                            value={l.rate}
                            onChange={(e) => update(l.product_id, "rate", e.target.value)}
                          />
                        </td>
                        <td>
                          {(() => {
                            try {
                              return money(mulRound(milli(l.qty), paise(l.rate)));
                            } catch {
                              return "—";
                            }
                          })()}
                        </td>
                        <td>
                          <Button
                            variant="ghost"
                            size="icon"
                            aria-label={`Remove ${p?.name}`}
                            onClick={() => setLines(lines.filter((x) => x !== l))}
                          >
                            <Trash2 />
                          </Button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
              {!lines.length && <Empty title="Your bill is empty" note="No items added yet." />}
            </div>
          </section>
          <label>
            Notes
            <textarea
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              placeholder="Optional notes for this bill"
              rows={3}
            />
          </label>
        </div>
        <aside className="bill-summary">
          <h2>{purchase ? "Purchase summary" : "Bill summary"}</h2>
          <div className="summary-row">
            <span>Subtotal</span>
            <strong>{money(totals.subtotal)}</strong>
          </div>
          {!purchase && (
            <label>
              Discount (₹)
              <input
                aria-label="Discount"
                inputMode="decimal"
                value={discount}
                onChange={(e) => setDiscount(e.target.value)}
              />
            </label>
          )}
          {s.settings.gst_enabled && !purchase && (
            <div className="summary-row">
              <span>GST</span>
              <span>{money(totals.tax)}</span>
            </div>
          )}
          {totals.roundOff !== 0 && (
            <div className="summary-row">
              <span>Round off</span>
              <span>{money(totals.roundOff, true)}</span>
            </div>
          )}
          <div className="summary-row total">
            <span>Total</span>
            <span>{money(totals.total)}</span>
          </div>
          <label>
            Paid now (₹)
            <input
              aria-label="Paid now"
              inputMode="decimal"
              value={paid}
              onChange={(e) => setPaid(e.target.value)}
            />
          </label>
          {!purchase && (
            <label className="mt-4">
              Payment mode
              <select value={mode} onChange={(e) => setMode(e.target.value)}>
                {["CASH", "UPI", "CHEQUE", "BANK"].map((m) => (
                  <option key={m}>{m}</option>
                ))}
              </select>
            </label>
          )}
          <div className="summary-row">
            <span>Balance due</span>
            <strong>
              {money(
                totals.total -
                  (() => {
                    try {
                      return paise(paid);
                    } catch {
                      return 0;
                    }
                  })(),
              )}
            </strong>
          </div>
          {error && <p className="text-destructive text-xs mb-4">{error}</p>}
          {!purchase && negatives.length > 0 && (
            <p className="notice">{negatives.length} items exceed available stock.</p>
          )}
          <Button className="w-full" disabled={busy} onClick={() => void save()}>
            <Save />
            {busy ? "Saving..." : purchase ? "Save purchase" : "Save bill"}
          </Button>
          {!live && (
            <Button variant="outline" className="w-full mt-3" asChild>
              <Link to="/auth">Sign in to save</Link>
            </Button>
          )}
        </aside>
      </div>
    </>
  );
}
export function PaymentForm({
  onClose,
  customerId = "",
}: {
  onClose: () => void;
  customerId?: string;
}) {
  const { s, busy, action } = useBusiness();
  const [customer, setCustomer] = useState(customerId);
  const [amount, setAmount] = useState("");
  const [mode, setMode] = useState("CASH");
  const [date, setDate] = useState(today());
  const [reference, setReference] = useState("");
  const c = s.customers.find((c) => c.id === customer);
  const unpaid = s.bills
    .filter(
      (b) => b.customer_id === customer && b.status !== "CANCELLED" && b.total_paise > b.paid_paise,
    )
    .sort((a, b) => a.bill_date.localeCompare(b.bill_date));
  let plan = { allocations: [] as { id: string; amount: number }[], remaining: 0 };
  try {
    plan = allocate(
      paise(amount),
      unpaid.map((b) => ({ id: b.id, due: b.total_paise - b.paid_paise })),
    );
  } catch {
    /* input is incomplete */
  }
  return (
    <Modal title="Record payment" onClose={onClose}>
      <form
        onSubmit={async (e) => {
          e.preventDefault();
          try {
            if (
              await action("payment", {
                customer_id: customer,
                amount_paise: paise(amount),
                mode,
                paid_on: date,
                reference,
              })
            )
              onClose();
          } catch (e) {
            toast.error(e instanceof Error ? e.message : "Check amount");
          }
        }}
      >
        <div className="form-grid">
          <label className="full">
            Customer
            <select required value={customer} onChange={(e) => setCustomer(e.target.value)}>
              <option value="">Select customer</option>
              {s.customers.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.shop_name || c.name}
                </option>
              ))}
            </select>
          </label>
          {c && (
            <div className="notice full">
              Current pending: <strong>{money(balance(s, c))}</strong>
            </div>
          )}
          <label>
            Amount received (₹)
            <input
              aria-label="Amount received"
              required
              inputMode="decimal"
              value={amount}
              onChange={(e) => setAmount(e.target.value)}
            />
          </label>
          <label>
            Payment mode
            <select value={mode} onChange={(e) => setMode(e.target.value)}>
              {["CASH", "UPI", "CHEQUE", "BANK"].map((m) => (
                <option key={m}>{m}</option>
              ))}
            </select>
          </label>
          <label>
            Payment date
            <input type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          </label>
          <label>
            Reference
            <input value={reference} onChange={(e) => setReference(e.target.value)} />
          </label>
        </div>
        {plan.allocations.length > 0 && (
          <div className="mt-5">
            <h3 className="font-semibold mb-3">Allocation · oldest bills first</h3>
            {plan.allocations.map((a) => (
              <div className="summary-row" key={a.id}>
                <span>{unpaid.find((b) => b.id === a.id)?.bill_no}</span>
                <strong>{money(a.amount)}</strong>
              </div>
            ))}
          </div>
        )}
        {plan.remaining > 0 && (
          <p className="notice mt-5">
            {money(plan.remaining)} reduces opening balance or remains as customer credit.
          </p>
        )}
        <div className="sheet-footer">
          <Button variant="outline" type="button" onClick={onClose}>
            Cancel
          </Button>
          <Button disabled={busy} type="submit">
            <Wallet />
            {busy ? "Saving..." : "Save payment"}
          </Button>
        </div>
      </form>
    </Modal>
  );
}
export function BillDetail({ bill: b, onClose }: { bill: Bill; onClose: () => void }) {
  const { s, busy, action } = useBusiness();
  const [pay, setPay] = useState(false);
  const c = s.customers.find((c) => c.id === b.customer_id);
  return (
    <>
      <Modal title={b.bill_no} onClose={onClose} wide>
        <div className="flex justify-between gap-4">
          <div>
            <strong>{c?.shop_name || c?.name}</strong>
            <p className="text-muted-foreground text-xs mt-1">
              {b.bill_date} · Due {b.due_date || "on receipt"}
            </p>
          </div>
          <Status status={b.status} />
        </div>
        <div className="detail-metrics">
          <div>
            <small>Total amount</small>
            <strong>{money(b.total_paise)}</strong>
          </div>
          <div>
            <small>Amount paid</small>
            <strong className="text-primary">{money(b.paid_paise)}</strong>
          </div>
          <div>
            <small>Balance due</small>
            <strong className="text-destructive">{money(b.total_paise - b.paid_paise)}</strong>
          </div>
        </div>
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th>Item</th>
                <th>Qty</th>
                <th>Rate</th>
                <th>Amount</th>
              </tr>
            </thead>
            <tbody>
              {s.bill_items
                .filter((i) => i.bill_id === b.id)
                .map((i) => (
                  <tr key={i.id}>
                    <td>{i.product_name}</td>
                    <td>
                      {quantity(i.qty_milli)} {i.unit}
                    </td>
                    <td>{money(i.rate_paise)}</td>
                    <td>{money(i.line_total_paise)}</td>
                  </tr>
                ))}
            </tbody>
          </table>
        </div>
        <div className="summary-row">
          <span>Discount</span>
          <span>{money(b.discount_paise)}</span>
        </div>
        <div className="summary-row">
          <span>Tax</span>
          <span>{money(b.tax_paise)}</span>
        </div>
        <div className="sheet-footer flex-wrap">
          <Button variant="outline" onClick={() => billPdf(s, b)}>
            <Download />
            Invoice PDF
          </Button>
          {b.status !== "CANCELLED" && (
            <>
              <Button onClick={() => setPay(true)}>
                <Wallet />
                Record payment
              </Button>
              <Button
                variant="destructive"
                disabled={busy}
                onClick={async () => {
                  const reason = prompt(
                    "Why are you cancelling this bill? Stock will be restored.",
                  );
                  if (reason && (await action("cancel_bill", { id: b.id, reason }))) onClose();
                }}
              >
                Cancel bill
              </Button>
            </>
          )}
        </div>
      </Modal>
      {pay && <PaymentForm customerId={b.customer_id} onClose={() => setPay(false)} />}
    </>
  );
}
export function Bills() {
  const { s, live } = useBusiness();
  const [search, setSearch] = useState("");
  const [status, setStatus] = useState("all");
  const [detail, setDetail] = useState<string | null>(null);
  const b = s.bills.find((b) => b.id === detail);
  const rows = [...s.bills]
    .sort((a, b) => b.bill_date.localeCompare(a.bill_date))
    .filter(
      (b) =>
        `${b.bill_no} ${s.customers.find((c) => c.id === b.customer_id)?.name}`
          .toLowerCase()
          .includes(search.toLowerCase()) &&
        (status === "all" || b.status === status),
    );
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Sales & billing</div>
          <h1>Bills</h1>
          <p>
            {s.bills.length} invoices ·{" "}
            {money(
              s.bills
                .filter((b) => b.status !== "CANCELLED")
                .reduce((a, b) => a + b.total_paise, 0),
            )}{" "}
            total sales
          </p>
        </div>
        <div className="heading-actions">
          <Button variant="outline" onClick={() => exportCsv("bills", s.bills)}>
            <Download />
            Export
          </Button>
          <Button asChild>
            <Link to={live ? "/app/new-bill" : "/new-bill"}>
              <Plus />
              New bill
            </Link>
          </Button>
        </div>
      </div>
      <div className="toolbar">
        <SearchBox value={search} onChange={setSearch} placeholder="Search invoice or customer" />
        <select aria-label="Status" value={status} onChange={(e) => setStatus(e.target.value)}>
          <option value="all">All statuses</option>
          {["UNPAID", "PARTIAL", "PAID", "CANCELLED"].map((x) => (
            <option key={x}>{x}</option>
          ))}
        </select>
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th>Invoice</th>
              <th>Customer</th>
              <th>Date</th>
              <th>Total</th>
              <th>Balance due</th>
              <th>Status</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {rows.map((b) => (
              <tr key={b.id} className="clickable" onClick={() => setDetail(b.id)}>
                <td>
                  <strong>{b.bill_no}</strong>
                </td>
                <td>{s.customers.find((c) => c.id === b.customer_id)?.shop_name}</td>
                <td>{b.bill_date}</td>
                <td>{money(b.total_paise)}</td>
                <td>{money(b.total_paise - b.paid_paise)}</td>
                <td>
                  <Status status={b.status} />
                </td>
                <td>
                  <Button variant="ghost" size="icon" aria-label={`View ${b.bill_no}`}>
                    <Receipt />
                  </Button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {!rows.length && (
          <Empty title="No bills yet" note="Your invoices will appear here after your first sale.">
            <Button variant="outline" asChild>
              <Link to={live ? "/app/new-bill" : "/new-bill"}>
                <Plus />
                Create your first bill
              </Link>
            </Button>
          </Empty>
        )}
      </div>
      {b && <BillDetail bill={b} onClose={() => setDetail(null)} />}
    </>
  );
}
