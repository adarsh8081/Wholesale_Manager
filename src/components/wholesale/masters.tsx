import { useState } from "react";
import {
  Plus,
  Download,
  MoreHorizontal,
  Phone,
  MessageCircle,
  ArrowUpDown,
  Save,
  FileText,
  Pencil,
  Archive,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { toast } from "sonner";
import {
  money,
  quantity,
  paise,
  milli,
  balance,
  ageing,
  today,
  type Customer,
  type Product,
  type RecordRow,
} from "@/lib/wholesale/domain";
import { exportCsv, statementPdf } from "@/lib/wholesale/exports";
import { useBusiness, type Payload } from "./context";
import { Modal, Field, SearchBox, Empty, Status } from "./shared";
export function MasterForm({
  kind,
  row,
  onClose,
}: {
  kind: "customer" | "product" | "supplier";
  row?: RecordRow;
  onClose: () => void;
}) {
  const { busy, action, master } = useBusiness();
  const [v, setV] = useState<Record<string, string>>(() => {
    const result: Record<string, string> = {};
    if (row)
      for (const [k, x] of Object.entries(row)) {
        result[k] = k.endsWith("_paise")
          ? String(Number(x) / 100)
          : k.endsWith("_milli")
            ? String(Number(x) / 1000)
            : String(x ?? "");
      }
    result["unit"] = result["unit"] || "pkt";
    return result;
  });
  const update = (k: string, x: string) => setV({ ...v, [k]: x });
  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const payload: Payload = { name: v["name"] || "" };
      if (kind === "product") {
        for (const key of ["brand", "category", "unit"]) payload[key] = v[key] || "";
        for (const key of ["purchase_price_paise", "selling_price_paise", "mrp_paise"])
          payload[key] = paise(v[key] || "0");
        for (const key of ["stock_milli", "reorder_level_milli"])
          payload[key] = milli(v[key] || "0");
        payload["gst_rate_bp"] = Math.round(Number(v["gst_rate_bp"] || 0));
        const ok = row
          ? await master("product", payload, row.id)
          : await action("product", payload);
        if (ok) onClose();
      } else {
        for (const key of [
          "phone",
          "address",
          "gstin",
          "notes",
          ...(kind === "customer" ? ["shop_name", "area"] : []),
        ])
          payload[key] = v[key] || "";
        for (const key of kind === "customer"
          ? ["credit_limit_paise", "opening_balance_paise"]
          : ["opening_payable_paise"])
          payload[key] = paise(v[key] || "0");
        if (await master(kind, payload, row?.id)) onClose();
      }
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Check your entries");
    }
  };
  const fields =
    kind === "product"
      ? [
          ["Name", "name"],
          ["Brand", "brand"],
          ["Category", "category"],
          ["Purchase price (₹)", "purchase_price_paise"],
          ["Selling price (₹)", "selling_price_paise"],
          ["MRP (₹)", "mrp_paise"],
          ["Opening stock", "stock_milli"],
          ["Reorder level", "reorder_level_milli"],
          ["GST rate (basis points)", "gst_rate_bp"],
        ]
      : kind === "customer"
        ? [
            ["Customer name", "name"],
            ["Shop name", "shop_name"],
            ["Phone", "phone"],
            ["Area", "area"],
            ["Address", "address"],
            ["GSTIN", "gstin"],
            ["Credit limit (₹)", "credit_limit_paise"],
            ["Opening balance (₹)", "opening_balance_paise"],
            ["Notes", "notes"],
          ]
        : [
            ["Supplier name", "name"],
            ["Phone", "phone"],
            ["Address", "address"],
            ["GSTIN", "gstin"],
            ["Opening payable (₹)", "opening_payable_paise"],
            ["Notes", "notes"],
          ];
  return (
    <Modal title={`${row ? "Edit" : "Add"} ${kind}`} onClose={onClose}>
      <form onSubmit={save}>
        <div className="form-grid">
          {fields
            .filter(([, name]) => !(row && name === "stock_milli"))
            .map(([label = "", name = ""]) => (
              <Field
                key={name}
                label={label}
                name={name}
                value={v[name] || ""}
                onChange={update}
                required={name === "name"}
              />
            ))}
          {kind === "product" && (
            <label>
              Unit
              <select
                aria-label="Unit"
                value={v["unit"]}
                onChange={(e) => update("unit", e.target.value)}
              >
                {["kg", "g", "pkt", "box", "carton", "litre", "pcs"].map((u) => (
                  <option key={u}>{u}</option>
                ))}
              </select>
            </label>
          )}
        </div>
        <footer className="sheet-footer">
          <Button type="button" variant="outline" onClick={onClose}>
            Cancel
          </Button>
          <Button type="submit" disabled={busy}>
            <Save />
            {busy ? "Saving..." : "Save " + kind}
          </Button>
        </footer>
      </form>
    </Modal>
  );
}
export function Stock() {
  const { s, master, action, busy } = useBusiness();
  const [search, setSearch] = useState("");
  const [category, setCategory] = useState("all");
  const [low, setLow] = useState(false);
  const [edit, setEdit] = useState<Product | null | undefined>(undefined);
  const [adjust, setAdjust] = useState<Product | null>(null);
  const [delta, setDelta] = useState("");
  const [reason, setReason] = useState("");
  const products = s.products.filter(
    (p) =>
      p.is_active &&
      `${p.name} ${p.brand}`.toLowerCase().includes(search.toLowerCase()) &&
      (category === "all" || p.category === category) &&
      (!low || p.stock_milli <= p.reorder_level_milli),
  );
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Inventory</div>
          <h1>Stock & products</h1>
          <p>{s.products.filter((p) => p.is_active).length} products in your catalogue</p>
        </div>
        <div className="heading-actions">
          <Button variant="outline" onClick={() => exportCsv("products", s.products)}>
            <Download />
            Export
          </Button>
          <Button onClick={() => setEdit(null)}>
            <Plus />
            Add product
          </Button>
        </div>
      </div>
      <div className="toolbar">
        <SearchBox value={search} onChange={setSearch} placeholder="Search products or brands" />
        <select
          aria-label="Category"
          value={category}
          onChange={(e) => setCategory(e.target.value)}
        >
          <option value="all">All categories</option>
          {[...new Set(s.products.map((p) => p.category))].map((c) => (
            <option key={c}>{c}</option>
          ))}
        </select>
        <Button variant={low ? "secondary" : "outline"} onClick={() => setLow(!low)}>
          Low stock
        </Button>
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th>Product</th>
              <th>Category</th>
              <th>Available stock</th>
              <th>Purchase price</th>
              <th>Selling price</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {products.map((p) => (
              <tr key={p.id}>
                <td>
                  <strong>{p.name}</strong>
                  <small>{p.brand}</small>
                </td>
                <td>{p.category}</td>
                <td>
                  <strong>
                    {quantity(p.stock_milli)} {p.unit}
                  </strong>
                  <small>Reorder at {quantity(p.reorder_level_milli)}</small>
                </td>
                <td>{money(p.purchase_price_paise)}</td>
                <td>{money(p.selling_price_paise)}</td>
                <td>
                  <span className={`pill ${p.stock_milli <= p.reorder_level_milli ? "due" : ""}`}>
                    {p.stock_milli <= p.reorder_level_milli ? "Low stock" : "In stock"}
                  </span>
                </td>
                <td>
                  <div className="flex gap-1">
                    <Button
                      variant="ghost"
                      size="icon"
                      aria-label={`Edit ${p.name}`}
                      title="Edit product"
                      onClick={() => setEdit(p)}
                    >
                      <Pencil />
                    </Button>
                    <Button
                      variant="ghost"
                      size="icon"
                      aria-label={`Adjust ${p.name}`}
                      title="Adjust stock"
                      onClick={() => {
                        setAdjust(p);
                        setDelta("");
                        setReason("");
                      }}
                    >
                      <ArrowUpDown />
                    </Button>
                    <Button
                      variant="ghost"
                      size="icon"
                      aria-label={`Deactivate ${p.name}`}
                      title="Deactivate"
                      onClick={() => {
                        if (confirm(`Deactivate ${p.name}?`))
                          void master("product", { ...p, is_active: false } as Payload, p.id);
                      }}
                    >
                      <Archive />
                    </Button>
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {!products.length && <Empty title="No products found" />}
      </div>
      {edit !== undefined && (
        <MasterForm
          kind="product"
          {...(edit ? { row: edit } : {})}
          onClose={() => setEdit(undefined)}
        />
      )}{" "}
      {adjust && (
        <Modal title={`Adjust stock · ${adjust.name}`} onClose={() => setAdjust(null)}>
          <p className="text-muted-foreground mb-5">
            Current stock: {quantity(adjust.stock_milli)} {adjust.unit}
          </p>
          <form
            onSubmit={async (e) => {
              e.preventDefault();
              try {
                const negative = delta.startsWith("-");
                const q = milli(negative ? delta.slice(1) : delta) * (negative ? -1 : 1);
                if (
                  await action("adjust_stock", {
                    product_id: adjust.id,
                    qty_delta_milli: q,
                    reason,
                  })
                )
                  setAdjust(null);
              } catch (e) {
                toast.error(e instanceof Error ? e.message : "Invalid quantity");
              }
            }}
          >
            <div className="form-grid">
              <label>
                Quantity change (+ / −)
                <input value={delta} onChange={(e) => setDelta(e.target.value)} required />
              </label>
              <label>
                Reason
                <select value={reason} onChange={(e) => setReason(e.target.value)} required>
                  <option value="">Select reason</option>
                  <option>Damage</option>
                  <option>Correction</option>
                  <option>Opening</option>
                </select>
              </label>
            </div>
            <div className="sheet-footer">
              <Button disabled={busy} type="submit">
                Save adjustment
              </Button>
            </div>
          </form>
        </Modal>
      )}
    </>
  );
}
export function Customers() {
  const { s } = useBusiness();
  const [search, setSearch] = useState("");
  const [area, setArea] = useState("all");
  const [onlyDue, setOnlyDue] = useState(false);
  const [edit, setEdit] = useState<Customer | null | undefined>(undefined);
  const [detail, setDetail] = useState<Customer | null>(null);
  const rows = s.customers.filter(
    (c) =>
      c.is_active &&
      `${c.name} ${c.shop_name} ${c.phone}`.toLowerCase().includes(search.toLowerCase()) &&
      (area === "all" || c.area === area) &&
      (!onlyDue || balance(s, c) > 0),
  );
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Your network</div>
          <h1>Customers</h1>
          <p>
            {s.customers.length} customers ·{" "}
            {money(s.customers.reduce((a, c) => a + Math.max(0, balance(s, c)), 0))} total pending
          </p>
        </div>
        <div className="heading-actions">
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
            Export
          </Button>
          <Button onClick={() => setEdit(null)}>
            <Plus />
            Add customer
          </Button>
        </div>
      </div>
      <div className="toolbar">
        <SearchBox
          value={search}
          onChange={setSearch}
          placeholder="Search customers, shops or phone"
        />
        <select aria-label="Area" value={area} onChange={(e) => setArea(e.target.value)}>
          <option value="all">All areas</option>
          {[...new Set(s.customers.map((c) => c.area))].map((a) => (
            <option key={a}>{a}</option>
          ))}
        </select>
        <Button variant={onlyDue ? "secondary" : "outline"} onClick={() => setOnlyDue(!onlyDue)}>
          Pending balance
        </Button>
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th>Customer / Shop</th>
              <th>Area</th>
              <th>Phone</th>
              <th>Credit limit</th>
              <th>Pending balance</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((c) => (
              <tr key={c.id} className="clickable">
                <td onClick={() => setDetail(c)}>
                  <div className="flex items-center gap-3">
                    <div className="avatar">
                      {c.name
                        .split(" ")
                        .map((x) => x[0])
                        .slice(0, 2)
                        .join("")}
                    </div>
                    <div>
                      <strong>{c.shop_name || c.name}</strong>
                      <small>{c.name}</small>
                    </div>
                  </div>
                </td>
                <td onClick={() => setDetail(c)}>{c.area}</td>
                <td>{c.phone}</td>
                <td>{c.credit_limit_paise ? money(c.credit_limit_paise) : "No limit"}</td>
                <td>
                  <strong className={balance(s, c) > 0 ? "text-destructive" : "text-primary"}>
                    {money(balance(s, c))}
                  </strong>
                </td>
                <td>
                  <Button
                    variant="ghost"
                    size="icon"
                    title="Customer details"
                    aria-label={`View ${c.name}`}
                    onClick={() => setDetail(c)}
                  >
                    <MoreHorizontal />
                  </Button>
                  <Button
                    variant="ghost"
                    size="icon"
                    title="Edit customer"
                    aria-label={`Edit ${c.name}`}
                    onClick={() => setEdit(c)}
                  >
                    <Pencil />
                  </Button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {!rows.length && <Empty title="No customers found" />}
      </div>
      {edit !== undefined && (
        <MasterForm
          kind="customer"
          {...(edit ? { row: edit } : {})}
          onClose={() => setEdit(undefined)}
        />
      )}{" "}
      {detail && <CustomerDetail customer={detail} onClose={() => setDetail(null)} />}
    </>
  );
}
export function CustomerDetail({
  customer: c,
  onClose,
}: {
  customer: Customer;
  onClose: () => void;
}) {
  const { s } = useBusiness();
  const [tab, setTab] = useState("Bills");
  const bills = s.bills.filter((b) => b.customer_id === c.id);
  const payments = s.payments.filter((p) => p.customer_id === c.id);
  const buckets = ageing(s, c, today());
  return (
    <Modal title={c.shop_name || c.name} onClose={onClose} wide>
      <p className="text-muted-foreground">
        {c.name} · {c.area} · {c.phone}
      </p>
      <div className="detail-metrics">
        <div>
          <small>Pending balance</small>
          <strong className="text-destructive">{money(balance(s, c))}</strong>
        </div>
        <div>
          <small>Total purchases</small>
          <strong>
            {money(
              bills.filter((b) => b.status !== "CANCELLED").reduce((a, b) => a + b.total_paise, 0),
            )}
          </strong>
        </div>
        <div>
          <small>Credit limit</small>
          <strong>{c.credit_limit_paise ? money(c.credit_limit_paise) : "No limit"}</strong>
        </div>
      </div>
      <div className="flex gap-2 flex-wrap mb-6">
        <Button variant="outline" asChild>
          <a href={`tel:${c.phone}`}>
            <Phone />
            Call
          </a>
        </Button>
        <Button variant="outline" asChild>
          <a
            target="_blank"
            rel="noreferrer"
            href={`https://wa.me/91${c.phone.replace(/\D/g, "")}?text=${encodeURIComponent(`Hello ${c.name}, your pending balance with ${s.settings.business_name} is ${money(balance(s, c))}. Please arrange payment. Thank you.`)}`}
          >
            <MessageCircle />
            WhatsApp reminder
          </a>
        </Button>
        <Button variant="outline" onClick={() => statementPdf(s, c)}>
          <Download />
          Statement PDF
        </Button>
      </div>
      <div className="tabs mb-5">
        {["Bills", "Payments", "Items", "Statement"].map((t) => (
          <Button
            key={t}
            variant="ghost"
            size="sm"
            data-active={tab === t}
            onClick={() => setTab(t)}
          >
            {t}
          </Button>
        ))}
      </div>
      {tab === "Bills" && (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th>Invoice</th>
                <th>Date</th>
                <th>Amount</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {bills.map((b) => (
                <tr key={b.id}>
                  <td>{b.bill_no}</td>
                  <td>{b.bill_date}</td>
                  <td>{money(b.total_paise)}</td>
                  <td>
                    <Status status={b.status} />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {!bills.length && <Empty title="No bills yet" />}
        </div>
      )}
      {tab === "Payments" && (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th>Date</th>
                <th>Mode</th>
                <th>Amount</th>
              </tr>
            </thead>
            <tbody>
              {payments
                .filter((p) => !p.is_void)
                .map((p) => (
                  <tr key={p.id}>
                    <td>{p.paid_on}</td>
                    <td>{p.mode}</td>
                    <td>{money(p.amount_paise)}</td>
                  </tr>
                ))}
            </tbody>
          </table>
          {!payments.length && <Empty title="No payments yet" />}
        </div>
      )}
      {tab === "Items" && (
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th>Product</th>
                <th>Quantity</th>
                <th>Amount</th>
              </tr>
            </thead>
            <tbody>
              {s.bill_items
                .filter((i) => bills.some((b) => b.id === i.bill_id && b.status !== "CANCELLED"))
                .map((i) => (
                  <tr key={i.id}>
                    <td>{i.product_name}</td>
                    <td>
                      {quantity(i.qty_milli)} {i.unit}
                    </td>
                    <td>{money(i.line_total_paise)}</td>
                  </tr>
                ))}
            </tbody>
          </table>
        </div>
      )}
      {tab === "Statement" && (
        <>
          <div className="detail-metrics">
            {["Not due", "1–30 days", "31–60 days", "60+ / opening"].map((label, i) => (
              <div key={label}>
                <small>{label}</small>
                <strong>{money(buckets[i] || 0)}</strong>
              </div>
            ))}
          </div>
          <p className="text-sm text-muted-foreground">
            Opening balance: {money(c.opening_balance_paise)}
          </p>
          <Button variant="outline" onClick={() => statementPdf(s, c)}>
            <FileText />
            Download full statement
          </Button>
        </>
      )}
    </Modal>
  );
}
export function Suppliers() {
  const { s } = useBusiness();
  const [search, setSearch] = useState("");
  const [edit, setEdit] = useState<RecordRow | null | undefined>();
  return (
    <>
      <div className="page-heading">
        <div>
          <div className="eyebrow">Purchasing</div>
          <h1>Suppliers</h1>
          <p>{s.suppliers.length} suppliers</p>
        </div>
        <Button onClick={() => setEdit(null)}>
          <Plus />
          Add supplier
        </Button>
      </div>
      <div className="toolbar">
        <SearchBox value={search} onChange={setSearch} placeholder="Search suppliers" />
      </div>
      <div className="table-wrap">
        <table className="data-table">
          <thead>
            <tr>
              <th>Name</th>
              <th>Phone</th>
              <th>Address</th>
              <th>Amount payable</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {s.suppliers
              .filter((x) => String(x["name"]).toLowerCase().includes(search.toLowerCase()))
              .map((x) => (
                <tr key={x.id}>
                  <td>
                    <strong>{String(x["name"])}</strong>
                  </td>
                  <td>{String(x["phone"] || "")}</td>
                  <td>{String(x["address"] || "")}</td>
                  <td>
                    {money(
                      Number(x["opening_payable_paise"] || 0) +
                        s.purchases
                          .filter((p) => p["supplier_id"] === x.id)
                          .reduce(
                            (a, p) => a + Number(p["total_paise"]) - Number(p["paid_paise"]),
                            0,
                          ),
                    )}
                  </td>
                  <td>
                    <Button
                      variant="ghost"
                      size="icon"
                      aria-label={`Edit ${String(x["name"])}`}
                      onClick={() => setEdit(x)}
                    >
                      <Pencil />
                    </Button>
                  </td>
                </tr>
              ))}
          </tbody>
        </table>
        {!s.suppliers.length && (
          <Empty title="No suppliers yet" note="Your supplier records will appear here." />
        )}
      </div>
      {edit !== undefined && (
        <MasterForm
          kind="supplier"
          {...(edit ? { row: edit } : {})}
          onClose={() => setEdit(undefined)}
        />
      )}
    </>
  );
}
