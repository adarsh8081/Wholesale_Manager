---
title: GST Notes (verify with your CA)
---
# GST Notes
Default: `gst_enabled = 0`. Columns exist (`hsn`, `gst_rate_bp`, `gstin`, `tax_*`) so GST can be switched on later.
If enabled: invoice must show seller GSTIN, buyer GSTIN (B2B), HSN, taxable value, CGST+SGST (same state) or IGST (other state),
invoice number (unique per FY), date. Many staples (unbranded grains) may be 0%/exempt — **do not hard-code rates;
let the user set rate per product.** Confirm every rule with a Chartered Accountant before relying on it. Use tax-exclusive prices
unless setting `prices_include_tax = 1`.
