-- Wholesale Manager — SQLite reference schema (v1). Implement in Drift; keep names identical.
-- Money = INTEGER paise. Quantity = INTEGER milli-units. Dates = INTEGER epoch ms (UTC) unless noted.
PRAGMA foreign_keys = ON;

CREATE TABLE customers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, shop_name TEXT, phone TEXT, address TEXT, area TEXT, gstin TEXT,
  credit_limit_paise INTEGER NOT NULL DEFAULT 0,        -- 0 = no limit
  opening_balance_paise INTEGER NOT NULL DEFAULT 0,     -- + means customer owes us
  notes TEXT, is_active INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
);
CREATE INDEX idx_customers_name ON customers(name);
CREATE INDEX idx_customers_phone ON customers(phone);

CREATE TABLE suppliers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, phone TEXT, address TEXT, gstin TEXT, notes TEXT,
  opening_payable_paise INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
);

CREATE TABLE products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, brand TEXT, category TEXT,
  unit TEXT NOT NULL,                                   -- kg|g|pkt|box|carton|litre|pcs
  pack_size_milli INTEGER NOT NULL DEFAULT 1000,        -- units per carton etc.
  hsn TEXT, gst_rate_bp INTEGER NOT NULL DEFAULT 0,
  purchase_price_paise INTEGER NOT NULL DEFAULT 0,      -- last/default cost per unit
  selling_price_paise INTEGER NOT NULL DEFAULT 0, mrp_paise INTEGER NOT NULL DEFAULT 0,
  stock_milli INTEGER NOT NULL DEFAULT 0,               -- cached Σ stock_movements
  reorder_level_milli INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
);
CREATE INDEX idx_products_name ON products(name);
CREATE INDEX idx_products_brand ON products(brand);

CREATE TABLE bills (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  bill_no TEXT NOT NULL UNIQUE, fy TEXT NOT NULL,       -- e.g. '2026-27'
  customer_id INTEGER NOT NULL REFERENCES customers(id),
  bill_date INTEGER NOT NULL, due_date INTEGER,
  subtotal_paise INTEGER NOT NULL, discount_paise INTEGER NOT NULL DEFAULT 0,
  tax_paise INTEGER NOT NULL DEFAULT 0, round_off_paise INTEGER NOT NULL DEFAULT 0,
  total_paise INTEGER NOT NULL,
  paid_paise INTEGER NOT NULL DEFAULT 0,                -- cached Σ active allocations
  status TEXT NOT NULL DEFAULT 'UNPAID',                -- UNPAID|PARTIAL|PAID|CANCELLED
  notes TEXT, cancelled_at INTEGER, cancel_reason TEXT,
  created_at INTEGER NOT NULL
);
CREATE INDEX idx_bills_customer ON bills(customer_id, bill_date);
CREATE INDEX idx_bills_status ON bills(status, due_date);
CREATE INDEX idx_bills_date ON bills(bill_date);

CREATE TABLE bill_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  bill_id INTEGER NOT NULL REFERENCES bills(id),
  product_id INTEGER NOT NULL REFERENCES products(id),
  product_name TEXT NOT NULL, unit TEXT NOT NULL,       -- snapshots
  qty_milli INTEGER NOT NULL, rate_paise INTEGER NOT NULL, cost_paise INTEGER NOT NULL,
  discount_paise INTEGER NOT NULL DEFAULT 0, tax_bp INTEGER NOT NULL DEFAULT 0,
  taxable_paise INTEGER NOT NULL, tax_paise INTEGER NOT NULL DEFAULT 0, line_total_paise INTEGER NOT NULL
);
CREATE INDEX idx_bill_items_bill ON bill_items(bill_id);
CREATE INDEX idx_bill_items_product ON bill_items(product_id);

CREATE TABLE payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  customer_id INTEGER NOT NULL REFERENCES customers(id),
  amount_paise INTEGER NOT NULL CHECK (amount_paise > 0),
  mode TEXT NOT NULL DEFAULT 'CASH',                    -- CASH|UPI|CHEQUE|BANK
  paid_on INTEGER NOT NULL, reference TEXT, notes TEXT,
  is_void INTEGER NOT NULL DEFAULT 0, void_reason TEXT, created_at INTEGER NOT NULL
);
CREATE INDEX idx_payments_customer ON payments(customer_id, paid_on);

CREATE TABLE payment_allocations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  payment_id INTEGER NOT NULL REFERENCES payments(id),
  bill_id INTEGER NOT NULL REFERENCES bills(id),
  amount_paise INTEGER NOT NULL CHECK (amount_paise > 0),
  is_void INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_alloc_bill ON payment_allocations(bill_id);
CREATE INDEX idx_alloc_payment ON payment_allocations(payment_id);

CREATE TABLE purchases (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  supplier_id INTEGER REFERENCES suppliers(id), invoice_no TEXT, purchase_date INTEGER NOT NULL,
  total_paise INTEGER NOT NULL, paid_paise INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'ACTIVE', notes TEXT, created_at INTEGER NOT NULL
);
CREATE TABLE purchase_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  purchase_id INTEGER NOT NULL REFERENCES purchases(id),
  product_id INTEGER NOT NULL REFERENCES products(id),
  qty_milli INTEGER NOT NULL, cost_paise INTEGER NOT NULL, line_total_paise INTEGER NOT NULL
);

CREATE TABLE stock_movements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id),
  type TEXT NOT NULL,       -- OPENING|PURCHASE|PURCHASE_CANCEL|SALE|SALE_CANCEL|ADJUST
  qty_delta_milli INTEGER NOT NULL,
  ref_type TEXT, ref_id INTEGER, reason TEXT, created_at INTEGER NOT NULL
);
CREATE INDEX idx_stock_product ON stock_movements(product_id, created_at);

CREATE TABLE bill_sequences (fy TEXT PRIMARY KEY, last_no INTEGER NOT NULL DEFAULT 0);
CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
-- defaults: business_name, business_address, business_phone, gstin, bill_prefix='INV', gst_enabled=0,
-- prices_include_tax=0, allow_negative_stock=1, round_off=1, default_due_days=7, language='en',
-- notify_time='09:00', pin_hash=''
CREATE TABLE error_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT, at INTEGER NOT NULL, area TEXT, message TEXT, stack TEXT
);
