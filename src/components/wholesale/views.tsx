import { useState, useRef } from "react";
import { useServerFn } from "@tanstack/react-start";
import { useQueryClient } from "@tanstack/react-query";
import { restoreBackup } from "@/lib/wholesale/data.functions";
import { ProfileSettings } from "./profile";
import { Link } from "@tanstack/react-router";
import {
  Plus,
  ArrowUpRight,
  Wallet,
  Receipt,
  Package,
  Clock,
  ArrowRight,
  Download,
  TrendingUp,
  CheckCircle2,
  Bell,
  Save,
  Upload,
  Database,
  CalendarDays,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { toast } from "sonner";
import {
  money,
  quantity,
  balance,
  overdue,
  today,
  mulRound,
  csv,
  type Bill,
} from "@/lib/wholesale/domain";
import { download, exportCsv } from "@/lib/wholesale/exports";
import { useBusiness } from "./context";
import { Empty, Status } from "./shared";
import { PaymentForm, BillDetail } from "./billing";
import { CustomerDetail } from "./masters";
export function Dashboard() {
  const { s, live } = useBusiness();
  const [pay, setPay] = useState(false);
  const [detail, setDetail] = useState<string | null>(null);
  const [customer, setCustomer] = useState<string | null>(null);
  const now = today();
  const active = s.bills.filter((b) => b.status !== "CANCELLED");
  const daily = active.filter((b) => b.bill_date === now).reduce((a, b) => a + b.total_paise, 0);
  const pending = s.customers.reduce((a, c) => a + Math.max(0, balance(s, c)), 0);
  const overdueTotal = s.customers.reduce((a, c) => a + overdue(s, c, now), 0);
  const low = s.products.filter((p) => p.is_active && p.stock_milli <= p.reorder_level_milli);
  const owing = [...s.customers]
    .filter((c) => overdue(s, c, now) > 0)
    .sort((a, b) => overdue(s, b, now) - overdue(s, a, now));
  const week = Array.from({ length: 7 }, (_, i) => {
    const date = new Date(Date.now() - (6 - i) * 86400000);
    const iso = date.toISOString().slice(0, 10);
    return {
      label: date.toLocaleDateString("en-IN", { weekday: "short" }),
      amount: active.filter((b) => b.bill_date === iso).reduce((a, b) => a + b.total_paise, 0),
    };
  });
  const max = Math.max(10000, ...week.map((x) => x.amount));
  const sales = week.reduce((a, x) => a + x.amount, 0);
  const b = s.bills.find((b) => b.id === detail);
  const c = s.customers.find((c) => c.id === customer);
  const metrics = [
    {
      label: "Today's sales",
      value: money(daily),
      note: `${active.filter((b) => b.bill_date === now).length} bills created today`,
      icon: Receipt,
      kind: "",
    },
    {
      label: "Total pending",
      value: money(pending),
      note: `From ${s.customers.filter((c) => balance(s, c) > 0).length} customers`,
      icon: Wallet,
      kind: "",
    },
    {
      label: "Overdue payments",
      value: money(overdueTotal),
      note: `${owing.length} customers to follow up`,
      icon: Clock,
      kind: "danger",
    },
    {
      label: "Low stock items",
      value: String(low.length).padStart(2, "0"),
      note: low.length ? "Time to place an order" : "Your shelves are well stocked",
      icon: Package,
      kind: "warning",
    },
  ];
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">
            <span className="status-dot" />
            Your business at a glance
          </div>
          <h1>Let’s make it a good day.</h1>
          <p>
            {new Date().toLocaleDateString("en-IN", {
              weekday: "long",
              day: "numeric",
              month: "long",
              year: "numeric",
            })}{" "}
            <span className="mx-2">·</span> Here’s where your business stands.
          </p>
        </div>
        <div className="heading-actions">
          <Button variant="outline" onClick={() => setPay(true)}>
            <Wallet />
            Record payment
          </Button>
          <Button asChild>
            <Link to={live ? "/app/new-bill" : "/new-bill"}>
              <Plus />
              New bill
            </Link>
          </Button>
        </div>
      </div>
      <div className="metric-grid">
        {metrics.map((m) => (
          <div className="metric" key={m.label}>
            <div className="metric-label">
              {m.label}
              <span className={`metric-icon ${m.kind}`}>
                <m.icon size={17} />
              </span>
            </div>
            <div className="metric-value">{m.value}</div>
            <div className="metric-note">
              {m.kind === "danger" ? (
                <Clock size={11} />
              ) : m.kind === "warning" ? (
                <Package size={11} />
              ) : (
                <span className="status-dot" />
              )}
              {m.note}
            </div>
          </div>
        ))}
      </div>
      <div className="dashboard-grid">
        <div>
          <section className="trend-section">
            <div className="section-heading">
              <h2>Sales overview</h2>
              <span className="demo-badge">
                <CalendarDays size={12} />
                Last 7 days
              </span>
            </div>
            <div className="chart">
              <div className="chart-axis">
                {[1, 0.75, 0.5, 0.25, 0].map((v) => (
                  <span key={v}>{money(Math.round(max * v))}</span>
                ))}
              </div>
              <div className="chart-plot">
                {!sales && <div className="chart-zero">No sales recorded this week</div>}
                {week.map((d, i) => (
                  <div className="chart-bar" key={i}>
                    <svg
                      className="chart-bar-fill"
                      viewBox="0 0 26 150"
                      preserveAspectRatio="none"
                      height={Math.max(3, Math.round((d.amount / max) * 145))}
                      aria-label={`${d.label}: ${money(d.amount)}`}
                    >
                      <rect x="0" y="0" width="26" height="150" fill="currentColor" />
                    </svg>
                    <small>{d.label}</small>
                  </div>
                ))}
              </div>
            </div>
            <div className="chart-footer">
              <div>
                <span className="text-muted-foreground">This week’s sales</span>
                <strong>{money(sales)}</strong>
              </div>
              <div className="text-right">
                <span className="text-muted-foreground">Bills this week</span>
                <strong>
                  {
                    active.filter(
                      (b) =>
                        b.bill_date >=
                        new Date(Date.now() - 6 * 86400000).toISOString().slice(0, 10),
                    ).length
                  }
                </strong>
              </div>
            </div>
          </section>
          <div className="section-heading mt-6 mb-3">
            <h2>Quick actions</h2>
          </div>
          <div className="quick-actions">
            <Button variant="outline" className="quick-action" asChild>
              <Link to={live ? "/app/new-bill" : "/new-bill"}>
                <Receipt />
                Create a bill
              </Link>
            </Button>
            <Button variant="outline" className="quick-action" onClick={() => setPay(true)}>
              <Wallet />
              Record payment
            </Button>
            <Button variant="outline" className="quick-action" asChild>
              <Link to={live ? "/app/new-purchase" : "/new-purchase"}>
                <Package />
                Add purchase
              </Link>
            </Button>
          </div>
        </div>
        <section className="collections">
          <div className="section-heading">
            <h2>Payments to follow up</h2>
            <Button variant="link" size="sm" asChild>
              <Link to={live ? "/app/customers" : "/customers"}>
                View all
                <ArrowUpRight size={13} />
              </Link>
            </Button>
          </div>
          {owing.slice(0, 5).map((c) => (
            <div className="customer-mini" key={c.id}>
              <div className="avatar">
                {c.name
                  .split(" ")
                  .map((s) => s[0])
                  .slice(0, 2)
                  .join("")}
              </div>
              <div className="identity">
                <strong>{c.shop_name || c.name}</strong>
                <small>
                  {c.name} · {c.area}
                </small>
              </div>
              <div className="owed">
                <strong>{money(overdue(s, c, now))}</strong>
                <small>{c.opening_balance_paise ? "Opening balance" : "Overdue"}</small>
              </div>
              <Button
                variant="ghost"
                size="icon"
                aria-label={`View ${c.name}`}
                onClick={() => setCustomer(c.id)}
              >
                <ArrowUpRight size={14} />
              </Button>
            </div>
          ))}
          {!owing.length && (
            <Empty title="All caught up" note="No overdue payments to follow up." />
          )}
          <div className="collection-summary">
            <span>{owing.length} customers with overdue balances</span>
            <strong>{money(overdueTotal)}</strong>
          </div>
          <Button variant="outline" className="w-full" asChild>
            <Link to={live ? "/app/customers" : "/customers"}>
              View customer ledgers
              <ArrowRight />
            </Link>
          </Button>
        </section>
      </div>
      <div className="inventory-band">
        {low.length ? <Package size={23} /> : <CheckCircle2 size={23} />}
        <div>
          <strong>
            {low.length
              ? `${low.length} products need restocking`
              : "Your inventory is in good shape"}
          </strong>
          <p>
            {low.length
              ? "Check your low-stock items before the next order."
              : `${s.products.filter((p) => p.is_active).length} products tracked · No items below reorder level`}
          </p>
        </div>
        <Button variant="link" size="sm" className="band-action" asChild>
          <Link to={live ? "/app/stock" : "/stock"}>
            View stock
            <ArrowRight />
          </Link>
        </Button>
      </div>
      <section className="recent-section">
        <div className="section-heading">
          <h2>Recent bills</h2>
          <Button variant="link" size="sm" asChild>
            <Link to={live ? "/app/bills" : "/bills"}>
              All bills
              <ArrowUpRight />
            </Link>
          </Button>
        </div>
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th>Invoice no.</th>
                <th>Customer</th>
                <th>Date</th>
                <th>Amount</th>
                <th>Status</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {[...s.bills]
                .sort((a, b) => b.bill_date.localeCompare(a.bill_date))
                .slice(0, 5)
                .map((b) => (
                  <tr className="clickable" key={b.id} onClick={() => setDetail(b.id)}>
                    <td>
                      <strong>{b.bill_no}</strong>
                    </td>
                    <td>{s.customers.find((c) => c.id === b.customer_id)?.shop_name}</td>
                    <td>{b.bill_date}</td>
                    <td>{money(b.total_paise)}</td>
                    <td>
                      <Status status={b.status} />
                    </td>
                    <td>
                      <ArrowUpRight size={15} />
                    </td>
                  </tr>
                ))}
            </tbody>
          </table>
          {!s.bills.length && (
            <Empty
              title="A fresh start for your books"
              note="Your recent invoices will appear here."
            />
          )}
        </div>
      </section>
      {pay && <PaymentForm onClose={() => setPay(false)} />}{" "}
      {b && <BillDetail bill={b} onClose={() => setDetail(null)} />}{" "}
      {c && <CustomerDetail customer={c} onClose={() => setCustomer(null)} />}
    </>
  );
}
export function Purchases() {
  const { s, live } = useBusiness();
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Incoming inventory</div>
          <h1>Purchases</h1>
          <p>{s.purchases.length} purchases recorded</p>
        </div>
        <div className="heading-actions">
          <Button variant="outline" onClick={() => exportCsv("purchases", s.purchases)}>
            <Download />
            Export
          </Button>
          <Button asChild>
            <Link to={live ? "/app/new-purchase" : "/new-purchase"}>
              <Plus />
              New purchase
            </Link>
          </Button>
        </div>
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th>Invoice</th>
              <th>Supplier</th>
              <th>Date</th>
              <th>Total</th>
              <th>Paid</th>
              <th>Payable</th>
            </tr>
          </thead>
          <tbody>
            {s.purchases.map((p) => (
              <tr key={p.id}>
                <td>{String(p["invoice_no"] || "—")}</td>
                <td>
                  {String(
                    s.suppliers.find((x) => x.id === p["supplier_id"])?.["name"] || "No supplier",
                  )}
                </td>
                <td>{String(p["purchase_date"])}</td>
                <td>{money(Number(p["total_paise"]))}</td>
                <td>{money(Number(p["paid_paise"]))}</td>
                <td>{money(Number(p["total_paise"]) - Number(p["paid_paise"]))}</td>
              </tr>
            ))}
          </tbody>
        </table>
        {!s.purchases.length && (
          <Empty
            title="No purchases recorded"
            note="Incoming stock and supplier invoices will appear here."
          />
        )}
      </div>
    </>
  );
}
export function Reports() {
  const { s } = useBusiness();
  const [period, setPeriod] = useState("Month");
  const [view, setView] = useState("Sales");
  const d = new Date();
  const from =
    period === "Today"
      ? today()
      : period === "Week"
        ? new Date(Date.now() - 6 * 86400000).toISOString().slice(0, 10)
        : period === "Month"
          ? new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1)).toISOString().slice(0, 10)
          : `${d.getUTCFullYear() - (d.getUTCMonth() < 3 ? 1 : 0)}-04-01`;
  const bills = s.bills.filter(
    (b) => b.status !== "CANCELLED" && b.bill_date >= from && b.bill_date <= today(),
  );
  const items = s.bill_items.filter((i) => bills.some((b) => b.id === i.bill_id));
  const sales = bills.reduce((a, b) => a + b.subtotal_paise - b.discount_paise, 0);
  const cost = items.reduce((a, i) => a + mulRound(i.qty_milli, i.cost_paise), 0);
  const valuation = s.products.reduce(
    (a, p) => a + mulRound(p.stock_milli, p.purchase_price_paise),
    0,
  );
  const topProducts = s.products
    .map((p) => ({
      product: p.name,
      quantity: items.filter((i) => i.product_id === p.id).reduce((a, i) => a + i.qty_milli, 0),
      sales_paise: items
        .filter((i) => i.product_id === p.id)
        .reduce((a, i) => a + i.line_total_paise, 0),
    }))
    .filter((p) => p.quantity > 0)
    .sort((a, b) => b.sales_paise - a.sales_paise);
  const topCustomers = s.customers
    .map((c) => ({
      customer: c.shop_name || c.name,
      sales_paise: bills
        .filter((b) => b.customer_id === c.id)
        .reduce((a, b) => a + b.total_paise, 0),
      bills: bills.filter((b) => b.customer_id === c.id).length,
    }))
    .filter((c) => c.bills)
    .sort((a, b) => b.sales_paise - a.sales_paise);
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Know your numbers</div>
          <h1>Reports</h1>
          <p>
            {from} — {today()}
          </p>
        </div>
        <Button variant="outline" onClick={() => exportCsv("sales-report", bills)}>
          <Download />
          Export CSV
        </Button>
      </div>
      <div className="toolbar">
        <div className="tabs">
          {["Today", "Week", "Month", "FY"].map((p) => (
            <Button
              key={p}
              variant="ghost"
              size="sm"
              data-active={period === p}
              onClick={() => setPeriod(p)}
            >
              {p}
            </Button>
          ))}
        </div>
      </div>
      <div className="metric-grid">
        {[
          ["Net sales", sales],
          ["Cost of goods", cost],
          ["Gross profit", sales - cost],
          ["Stock valuation", valuation],
        ].map(([label, value]) => (
          <div className="metric" key={String(label)}>
            <div className="metric-label">
              {String(label)}
              <TrendingUp size={16} />
            </div>
            <div className="metric-value">{money(Number(value))}</div>
            <div className="metric-note">
              {label === "Stock valuation"
                ? "At latest purchase cost"
                : "Selected period · cancelled bills excluded"}
            </div>
          </div>
        ))}
      </div>
      <div className="tabs mt-7 mb-5">
        {["Sales", "Top products", "Top customers"].map((v) => (
          <Button
            key={v}
            variant="ghost"
            size="sm"
            data-active={view === v}
            onClick={() => setView(v)}
          >
            {v}
          </Button>
        ))}
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              {(view === "Sales"
                ? ["Invoice", "Date", "Net sales", "Tax", "Total"]
                : view === "Top products"
                  ? ["Product", "Quantity", "Sales"]
                  : ["Customer", "Bills", "Sales"]
              ).map((x) => (
                <th key={x}>{x}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {view === "Sales"
              ? bills.map((b) => (
                  <tr key={b.id}>
                    <td>{b.bill_no}</td>
                    <td>{b.bill_date}</td>
                    <td>{money(b.subtotal_paise - b.discount_paise)}</td>
                    <td>{money(b.tax_paise)}</td>
                    <td>{money(b.total_paise)}</td>
                  </tr>
                ))
              : view === "Top products"
                ? topProducts.map((p) => (
                    <tr key={p.product}>
                      <td>{p.product}</td>
                      <td>{quantity(p.quantity)}</td>
                      <td>{money(p.sales_paise)}</td>
                    </tr>
                  ))
                : topCustomers.map((c) => (
                    <tr key={c.customer}>
                      <td>{c.customer}</td>
                      <td>{c.bills}</td>
                      <td>{money(c.sales_paise)}</td>
                    </tr>
                  ))}
          </tbody>
        </table>
        {!bills.length && (
          <Empty
            title="No sales in this period"
            note="Try another period or create your first bill."
          />
        )}
      </div>
    </>
  );
}
export function Alerts() {
  const { s, live } = useBusiness();
  const [detail, setDetail] = useState<string | null>(null);
  const low = s.products.filter((p) => p.is_active && p.stock_milli <= p.reorder_level_milli);
  const due = s.customers.filter((c) => overdue(s, c, today()) > 0);
  const customer = s.customers.find((c) => c.id === detail);
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Stay one step ahead</div>
          <h1>Alerts</h1>
          <p>{low.length + due.length} items need your attention</p>
        </div>
      </div>
      <section className="form-section">
        <div className="section-heading">
          <h2>Payment follow-ups</h2>
          <span className="pill overdue">{due.length} customers</span>
        </div>
        {due.map((c) => (
          <div className="customer-mini" key={c.id}>
            <div className="metric-icon danger">
              <Clock size={17} />
            </div>
            <div className="identity">
              <strong>{c.shop_name || c.name}</strong>
              <small>
                {c.name} · {c.area}
              </small>
            </div>
            <div className="owed">
              <strong>{money(overdue(s, c, today()))}</strong>
              <small>Overdue balance</small>
            </div>
            <Button variant="outline" size="sm" onClick={() => setDetail(c.id)}>
              Follow up
              <ArrowUpRight />
            </Button>
          </div>
        ))}
        {!due.length && <Empty title="No overdue payments" />}
      </section>
      <section>
        <div className="section-heading">
          <h2>Low stock</h2>
          <span className="pill due">{low.length} products</span>
        </div>
        {low.map((p) => (
          <div className="customer-mini" key={p.id}>
            <div className="metric-icon warning">
              <Package size={17} />
            </div>
            <div className="identity">
              <strong>{p.name}</strong>
              <small>
                {p.brand} · Reorder at {quantity(p.reorder_level_milli)} {p.unit}
              </small>
            </div>
            <div className="owed">
              <strong>
                {quantity(p.stock_milli)} {p.unit}
              </strong>
            </div>
            <Button variant="outline" size="sm" asChild>
              <Link to={live ? "/app/new-purchase" : "/new-purchase"}>
                Restock
                <Plus />
              </Link>
            </Button>
          </div>
        ))}
        {!low.length && <Empty title="Stock levels look healthy" />}
      </section>
      {customer && <CustomerDetail customer={customer} onClose={() => setDetail(null)} />}
    </>
  );
}
export function Settings() {
  const { s, busy, live, master } = useBusiness();
  const fileInput = useRef<HTMLInputElement>(null);
  const restore = useServerFn(restoreBackup);
  const query = useQueryClient();
  const [restoring, setRestoring] = useState(false);
  const [v, setV] = useState(s.settings);
  const [saved, setSaved] = useState(false);
  const change = (k: string, x: string | boolean) => {
    setV({ ...v, [k]: x });
    setSaved(false);
  };
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Your business, your way</div>
          <h1>Settings & backup</h1>
          <p>Business details and billing preferences</p>
        </div>
        <Button
          disabled={busy}
          onClick={async () => {
            if (await master("settings", v)) setSaved(true);
          }}
        >
          <Save />
          {saved ? "Saved" : "Save changes"}
        </Button>
      </div>
      <div className="settings-wrap">
        {live && <ProfileSettings profile={s.profile} />}
        <section className="form-section">
          <h2>Business information</h2>
          <div className="form-grid">
            <label className="full">
              Business name
              <input
                value={v.business_name}
                onChange={(e) => change("business_name", e.target.value)}
              />
            </label>
            <label className="full">
              Address
              <input
                value={v.business_address}
                onChange={(e) => change("business_address", e.target.value)}
              />
            </label>
            <label>
              Business phone
              <input
                value={v.business_phone}
                onChange={(e) => change("business_phone", e.target.value)}
              />
            </label>
            <label>
              GSTIN
              <input value={v.gstin} onChange={(e) => change("gstin", e.target.value)} />
            </label>
            <label>
              Bill prefix
              <input
                value={v.bill_prefix}
                onChange={(e) => change("bill_prefix", e.target.value)}
              />
            </label>
          </div>
        </section>
        <section className="form-section">
          <h2>Billing preferences</h2>
          {[
            {
              key: "gst_enabled",
              label: "GST billing",
              note: "Apply the GST rate set for each product",
            },
            {
              key: "round_off",
              label: "Round total to nearest rupee",
              note: "Half a rupee rounds upward",
            },
            {
              key: "allow_negative_stock",
              label: "Allow negative stock",
              note: "Warn before saving a bill that exceeds available stock",
            },
          ].map((x) => (
            <label className="toggle-row" key={x.key}>
              <div>
                <strong>{x.label}</strong>
                <small>{x.note}</small>
              </div>
              <input
                type="checkbox"
                checked={Boolean(v[x.key])}
                onChange={(e) => change(x.key, e.target.checked)}
              />
            </label>
          ))}
        </section>
        <section className="form-section">
          <h2>Data & backup</h2>
          <input
            ref={fileInput}
            type="file"
            accept="application/json,.json"
            className="hidden"
            aria-label="Restore backup file"
            onChange={async (e) => {
              const file = e.target.files?.[0];
              if (!file) return;
              if (!live) {
                toast("Sign in before restoring a backup");
                return;
              }
              if (file.size > 20 * 1024 * 1024) {
                toast.error("Backup must be under 20 MB");
                return;
              }
              if (
                !confirm(
                  "Restore this backup into an empty workspace? Existing business data will not be overwritten.",
                )
              )
                return;
              setRestoring(true);
              try {
                const parsed: unknown = JSON.parse(await file.text());
                const backup = JSON.parse(JSON.stringify(parsed));
                await restore({ data: { backup } });
                await query.invalidateQueries({ queryKey: ["business"] });
                toast.success("Backup restored");
              } catch (err) {
                toast.error(err instanceof Error ? err.message : "Invalid backup");
              } finally {
                setRestoring(false);
                e.target.value = "";
              }
            }}
          />
          <div className="flex gap-3 flex-wrap">
            <Button
              variant="outline"
              disabled={restoring}
              onClick={() => fileInput.current?.click()}
            >
              <Upload />
              {restoring ? "Restoring..." : "Restore backup"}
            </Button>
            <Button
              variant="outline"
              onClick={() =>
                download(
                  `wholesale-backup-${today()}.json`,
                  JSON.stringify(
                    {
                      version: 1,
                      exported_at: new Date().toISOString(),
                      data: { ...s, profile: undefined },
                    },
                    null,
                    2,
                  ),
                  "application/json",
                )
              }
            >
              <Database />
              Download backup
            </Button>
            <Button variant="outline" onClick={() => exportCsv("stock", s.products)}>
              <Download />
              Export stock CSV
            </Button>
            <Button
              variant="outline"
              onClick={() =>
                exportCsv(
                  "customers",
                  s.customers.map((c) => ({ ...c, balance_paise: balance(s, c) })),
                )
              }
            >
              <Download />
              Export customers CSV
            </Button>
          </div>
        </section>
        <section>
          <h2 className="font-bold mb-4">Account</h2>
          <span className="demo-badge">
            <span className="status-dot" />
            {live
              ? "Business data saved in Lovable Cloud"
              : "Sample workspace · no business data saved"}
          </span>
        </section>
      </div>
    </>
  );
}
